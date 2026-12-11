extends Node2D
class_name IntroTutorial

## Điều phối đoạn mở đầu Stage 1:
## 1. Khóa tạm người chơi (~1.7s): mèo rơi từ hốc trần xuống sàn, bẹp nhẹ kèm bụi đất,
##    nảy dậy chớp mắt, rồi 4 bong bóng phím (A, D, Chuột trái, Chuột phải) nổi lên phía trên đầu mèo.
## 2. Mở khóa dần từng thao tác thật theo thứ tự A -> D -> Chuột trái -> Chuột phải.
##    Mỗi lần thực hiện đúng thao tác thật, bong bóng tương ứng vỡ đi và các quả còn lại
##    trượt gom cân giữa theo đầu mèo (không chặn tường vô hình nếu đi sang phòng kế bên).

signal tutorial_completed

enum Step {
	INTRO,
	MOVE_LEFT,
	MOVE_RIGHT,
	PLACE_YARN,
	DETONATE_YARN,
	DONE
}

@export_group("References")
@export var player_path: NodePath
@export var camera_path: NodePath

@export_group("Intro Animation")
## Độ cao thả mèo tính từ vị trí đáp đất trên sàn (để rơi từ mép hốc trần phía trên xuống).
@export var drop_height: float = 156.0
## Thời gian mèo rơi từ trần xuống sàn (giây).
@export var drop_duration: float = 0.42
## Thời gian giữ dáng bẹp sau khi tiếp đất (giây).
@export var splat_hold_duration: float = 0.24

@export_group("Floating Bubbles")
## Độ cao tâm hàng bong bóng phía trên vị trí nhân vật.
@export var bubble_height_offset: float = -34.0
## Khoảng cách ngang giữa tâm các bong bóng liên tiếp.
@export var bubble_spacing: float = 27.0
## Độ mượt khi nhóm bong bóng trôi theo đầu mèo.
@export var follow_speed: float = 9.0
## Khoảng đệm tối thiểu tính từ mép khung nhìn camera để bong bóng không bị cắt.
@export var viewport_margin: float = 16.0

const BUBBLE_SCENE: PackedScene = preload("res://scenes/ui/tutorial_bubble.tscn")
const LANDING_DUST_FRAMES: SpriteFrames = preload("res://assets/sprites/landing_dust_frames.tres")
const ICON_A: Texture2D = preload("res://assets/sprites/tutorial_icon_a.png")
const ICON_D: Texture2D = preload("res://assets/sprites/tutorial_icon_d.png")
const ICON_LMB: Texture2D = preload("res://assets/sprites/tutorial_icon_lmb.png")
const ICON_RMB: Texture2D = preload("res://assets/sprites/tutorial_icon_rmb.png")

var _player: CatPlayer = null
var _camera: Camera2D = null
var _step: Step = Step.INTRO
var _bubbles: Array[TutorialBubble] = []
var _anchor_pos: Vector2 = Vector2.ZERO
var _intro_started: bool = false
var _player_base_sprite_pos: Vector2 = Vector2(0.0, -6.0)
var _remaining_pop_count: int = 0


func _ready() -> void:
	z_index = 40
	_resolve_references()
	if _player == null:
		push_warning("IntroTutorial: Không tìm thấy CatPlayer trong scene.")
		return
	
	if _player.animated_sprite:
		_player_base_sprite_pos = _player.animated_sprite.position
	
	# Khóa và ẩn tạm 1 frame trước khi đặt mèo lên mép trần để không bị nháy vị trí cũ
	_player.intro_locked = true
	_player.set_all_controls_enabled(false)
	_player.visible = false
	
	if not _player.yarn_placed.is_connected(_on_player_yarn_placed):
		_player.yarn_placed.connect(_on_player_yarn_placed)
	if not _player.yarn_detonated.is_connected(_on_player_yarn_detonated):
		_player.yarn_detonated.connect(_on_player_yarn_detonated)
	if not _player.respawn_reset.is_connected(_on_player_respawn_reset):
		_player.respawn_reset.connect(_on_player_respawn_reset)
	
	call_deferred("_start_intro_sequence")


func _resolve_references() -> void:
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as CatPlayer
	if _player == null and get_parent():
		_player = get_parent().get_node_or_null("Player") as CatPlayer
	
	if not camera_path.is_empty():
		_camera = get_node_or_null(camera_path) as Camera2D
	if _camera == null and get_parent():
		_camera = get_parent().get_node_or_null("Camera2D") as Camera2D


## Xác định mặt sàn thực tế ngay dưới chân mèo để điểm đáp đất luôn chuẩn dù có dời vị trí Player.
func _find_landing_position() -> Dictionary:
	var start_pos: Vector2 = _player.global_position
	var collider_bottom_offset: float = 6.0
	if _player.collision_shape and _player.collision_shape.shape is RectangleShape2D:
		var rect_shape: RectangleShape2D = _player.collision_shape.shape
		collider_bottom_offset = _player.collision_shape.position.y + rect_shape.size.y * 0.5
	
	var space_state := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(
		start_pos + Vector2(0.0, -8.0),
		start_pos + Vector2(0.0, 240.0),
		1 # Layer 1: Địa hình
	)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		var floor_y: float = hit["position"].y
		return {
			"landing_pos": Vector2(start_pos.x, floor_y - collider_bottom_offset),
			"floor_y": floor_y
		}
	
	return {
		"landing_pos": start_pos,
		"floor_y": start_pos.y + collider_bottom_offset
	}


## Chạy trọn chuỗi animation mở đầu (chỉ 1 lần duy nhất khi vào màn chơi).
func _start_intro_sequence() -> void:
	if _intro_started or _player == null or not is_instance_valid(_player):
		return
	_intro_started = true
	
	await get_tree().physics_frame
	if _player == null or not is_instance_valid(_player):
		return
	
	var landing_info: Dictionary = _find_landing_position()
	var landing_pos: Vector2 = landing_info["landing_pos"]
	var floor_y: float = landing_info["floor_y"]
	
	# Ghi nhận điểm hồi sinh chuẩn trên sàn (không phải vị trí đang treo trên trần)
	_player.set_spawn_position(landing_pos)
	_anchor_pos = landing_pos + Vector2(0.0, bubble_height_offset)
	
	# Giữ điểm thả nằm trong giới hạn phòng (y >= 6) để RoomCamera không nhảy lên phòng trên,
	# đồng thời tạm đưa z_index = 0 để mèo chui mượt từ phía sau mép trần đá xuống.
	var original_z: int = _player.z_index
	var drop_start_y: float = maxf(6.0, landing_pos.y - drop_height)
	var drop_start_pos: Vector2 = Vector2(landing_pos.x, drop_start_y)
	_player.global_position = drop_start_pos
	_player.velocity = Vector2.ZERO
	_player.z_index = 0
	_player.visible = true
	
	var spr: AnimatedSprite2D = _player.animated_sprite
	if spr:
		spr.flip_h = false
		spr.position = _player_base_sprite_pos
		spr.scale = Vector2(0.88, 1.15)
		if spr.sprite_frames and spr.sprite_frames.has_animation(&"fall_intro"):
			spr.play("fall_intro")
		else:
			spr.play("idle")
	
	# 1. Rơi từ hốc trần xuống sàn (gia tốc giống trọng lực)
	var fall_tween: Tween = create_tween().set_parallel(true)
	fall_tween.tween_property(_player, "global_position", landing_pos, drop_duration)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if spr:
		fall_tween.tween_property(spr, "scale", Vector2(0.84, 1.20), drop_duration)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall_tween.finished
	if not is_instance_valid(_player):
		return
	
	_player.z_index = original_z
	
	# 2. Tiếp đất bẹp dí kèm hiệu ứng bụi đất
	_spawn_landing_dust(Vector2(landing_pos.x, floor_y))
	if spr:
		if spr.sprite_frames and spr.sprite_frames.has_animation(&"splat"):
			spr.play("splat")
		spr.scale = Vector2(1.22, 0.78)
		spr.position.y = _player_base_sprite_pos.y + 2.0
		var splat_tween: Tween = create_tween().set_parallel(true)
		splat_tween.tween_property(spr, "scale", Vector2(1.0, 1.0), 0.14)\
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		splat_tween.tween_property(spr, "position:y", _player_base_sprite_pos.y, 0.14)\
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	
	await get_tree().create_timer(splat_hold_duration).timeout
	if not is_instance_valid(_player):
		return
	
	# 3. Nảy dậy về dáng bình thường và chớp mắt
	if spr:
		if spr.sprite_frames and spr.sprite_frames.has_animation(&"blink"):
			spr.play("blink")
		else:
			spr.play("idle")
		spr.scale = Vector2(0.84, 1.18)
		var recover_tween: Tween = create_tween()
		recover_tween.tween_property(spr, "position:y", _player_base_sprite_pos.y - 4.0, 0.09)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		recover_tween.parallel().tween_property(spr, "scale", Vector2(1.06, 0.94), 0.11)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		recover_tween.tween_property(spr, "position:y", _player_base_sprite_pos.y, 0.10)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		recover_tween.parallel().tween_property(spr, "scale", Vector2.ONE, 0.10)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await recover_tween.finished
	
	await get_tree().create_timer(0.32).timeout
	if not is_instance_valid(_player):
		return
	
	if spr:
		spr.scale = Vector2.ONE
		spr.position = _player_base_sprite_pos
		spr.play("idle")
	
	# 4. Nổi 4 bong bóng lên phía trên đầu mèo
	_spawn_tutorial_bubbles()
	await get_tree().create_timer(0.48).timeout
	if not is_instance_valid(_player):
		return
	
	# 5. Kết thúc khóa intro, mở bước 1 (A)
	_player.intro_locked = false
	_player.velocity = Vector2.ZERO
	if _player.fsm and _player.fsm.states.has("idle"):
		_player.fsm.transition_to("idle")
	_enter_step(Step.MOVE_LEFT)


func _spawn_landing_dust(floor_contact_pos: Vector2) -> void:
	var dust := AnimatedSprite2D.new()
	dust.sprite_frames = LANDING_DUST_FRAMES
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dust.z_index = 2
	# Mỗi frame bụi cao 14px, đặt đáy bụi chạm sát mặt sàn
	dust.global_position = floor_contact_pos + Vector2(0.0, -7.0)
	dust.animation_finished.connect(dust.queue_free)
	get_parent().add_child(dust)
	dust.play("puff")


func _spawn_tutorial_bubbles() -> void:
	var icons: Array[Texture2D] = [ICON_A, ICON_D, ICON_LMB, ICON_RMB]
	_bubbles.clear()
	_remaining_pop_count = icons.size()
	_anchor_pos = _compute_clamped_anchor(_player.global_position + Vector2(0.0, bubble_height_offset), icons.size())
	
	for i in range(icons.size()):
		var bubble: TutorialBubble = BUBBLE_SCENE.instantiate()
		bubble.icon_texture = icons[i]
		bubble.bob_phase = float(i) * 1.15
		bubble.z_index = 0
		var target_x: float = _get_slot_offset_x(i, icons.size())
		bubble.slot_offset_x = target_x
		add_child(bubble)
		bubble.global_position = _anchor_pos + Vector2(target_x, _get_arc_offset_y(target_x))
		bubble.pop_finished.connect(_on_bubble_pop_finished)
		bubble.play_appear(float(i) * 0.085, 0.34)
		_bubbles.append(bubble)


func _enter_step(new_step: Step) -> void:
	_step = new_step
	if _player == null or not is_instance_valid(_player):
		return
	
	match _step:
		Step.MOVE_LEFT:
			_player.can_move_left = true
			_player.can_move_right = false
			_player.can_place_yarn_input = false
			_player.can_detonate_yarn_input = false
		Step.MOVE_RIGHT:
			_player.can_move_left = true
			_player.can_move_right = true
			_player.can_place_yarn_input = false
			_player.can_detonate_yarn_input = false
		Step.PLACE_YARN:
			_player.can_move_left = true
			_player.can_move_right = true
			_player.can_place_yarn_input = true
			_player.can_detonate_yarn_input = false
		Step.DETONATE_YARN:
			_player.can_move_left = true
			_player.can_move_right = true
			_player.can_place_yarn_input = true
			_player.can_detonate_yarn_input = true
		Step.DONE:
			_player.set_all_controls_enabled(true)
			tutorial_completed.emit()
	
	_refresh_active_bubble()


func _refresh_active_bubble() -> void:
	var active_idx: int = _get_active_bubble_index()
	for i in range(_bubbles.size()):
		var b: TutorialBubble = _bubbles[i]
		if is_instance_valid(b) and not b.is_popped:
			b.set_active(i == active_idx)


func _get_active_bubble_index() -> int:
	match _step:
		Step.MOVE_LEFT:
			return 0
		Step.MOVE_RIGHT:
			return 1
		Step.PLACE_YARN:
			return 2
		Step.DETONATE_YARN:
			return 3
		_:
			return -1


func _get_active_bubble() -> TutorialBubble:
	var idx: int = _get_active_bubble_index()
	if idx >= 0 and idx < _bubbles.size():
		var b: TutorialBubble = _bubbles[idx]
		if is_instance_valid(b) and not b.is_popped:
			return b
	return null


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	
	_update_bubble_positions(delta)


func _physics_process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.intro_locked:
		return
	
	match _step:
		Step.MOVE_LEFT:
			if Input.is_action_pressed("move_left"):
				_pop_current_and_advance(Step.MOVE_RIGHT)
		Step.MOVE_RIGHT:
			if Input.is_action_pressed("move_right"):
				_pop_current_and_advance(Step.PLACE_YARN)


## Khi bấm nhầm nút chưa tới lượt, rung nhẹ bong bóng đang chờ để nhắc khéo.
func _input(event: InputEvent) -> void:
	if _player == null or not is_instance_valid(_player) or _player.intro_locked:
		return
	if _step == Step.INTRO or _step == Step.DONE:
		return
	
	var wrong_pressed: bool = false
	match _step:
		Step.MOVE_LEFT:
			if event.is_action_pressed("move_right") or event.is_action_pressed("place_yarn") or event.is_action_pressed("detonate_yarn"):
				wrong_pressed = true
		Step.MOVE_RIGHT:
			if event.is_action_pressed("place_yarn") or event.is_action_pressed("detonate_yarn"):
				wrong_pressed = true
		Step.PLACE_YARN:
			if event.is_action_pressed("detonate_yarn"):
				wrong_pressed = true
	
	if wrong_pressed:
		var active_b: TutorialBubble = _get_active_bubble()
		if active_b:
			active_b.play_nudge()


func _on_player_yarn_placed(_yarn: YarnBomb) -> void:
	if _step == Step.PLACE_YARN:
		_pop_current_and_advance(Step.DETONATE_YARN)


func _on_player_yarn_detonated() -> void:
	if _step == Step.DETONATE_YARN:
		_pop_current_and_advance(Step.DONE)


func _on_player_respawn_reset() -> void:
	# Không bao giờ phát lại intro khi người chơi hồi sinh; chỉ bám lại vị trí mới sau reset.
	if _player and is_instance_valid(_player):
		call_deferred("_resync_anchor_after_respawn")


func _resync_anchor_after_respawn() -> void:
	if _player and is_instance_valid(_player):
		var alive_count: int = _get_alive_bubbles().size()
		if alive_count > 0:
			_anchor_pos = _compute_clamped_anchor(_player.global_position + Vector2(0.0, bubble_height_offset), alive_count)


func _pop_current_and_advance(next_step: Step) -> void:
	var active_b: TutorialBubble = _get_active_bubble()
	if active_b:
		active_b.pop()
	_enter_step(next_step)


func _on_bubble_pop_finished(_bubble: TutorialBubble) -> void:
	_remaining_pop_count -= 1
	if _remaining_pop_count <= 0 and _step == Step.DONE:
		# Đợi các giọt pixel bắn ra tự tan hết rồi dọn nhẹ node tutorial
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self):
				queue_free()
		)


func _get_alive_bubbles() -> Array[TutorialBubble]:
	var alive: Array[TutorialBubble] = []
	for b in _bubbles:
		if is_instance_valid(b) and not b.is_popped:
			alive.append(b)
	return alive


func _get_slot_offset_x(index: int, total: int) -> float:
	return (float(index) - float(total - 1) * 0.5) * bubble_spacing


func _get_arc_offset_y(offset_x: float) -> float:
	# Uốn vòng cung rất nhẹ (~1–2px) để hàng bong bóng trông tự nhiên hơn
	return absf(offset_x) * 0.045


func _compute_clamped_anchor(raw_anchor: Vector2, alive_count: int) -> Vector2:
	if _camera == null or not is_instance_valid(_camera):
		return raw_anchor
	
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size == Vector2.ZERO or _camera.zoom.x <= 0.0 or _camera.zoom.y <= 0.0:
		return raw_anchor
	
	var visible_size: Vector2 = vp_size / _camera.zoom
	var half_vis: Vector2 = visible_size * 0.5
	var cam_pos: Vector2 = _camera.global_position
	
	var half_span_x: float = maxf(0.0, float(alive_count - 1) * 0.5 * bubble_spacing)
	var min_x: float = cam_pos.x - half_vis.x + viewport_margin + half_span_x
	var max_x: float = cam_pos.x + half_vis.x - viewport_margin - half_span_x
	var min_y: float = cam_pos.y - half_vis.y + viewport_margin
	var max_y: float = cam_pos.y + half_vis.y - viewport_margin
	
	var clamped_x: float = clampf(raw_anchor.x, min_x, max_x) if min_x <= max_x else cam_pos.x
	var clamped_y: float = clampf(raw_anchor.y, min_y, max_y) if min_y <= max_y else cam_pos.y
	return Vector2(clamped_x, clamped_y)


func _update_bubble_positions(delta: float) -> void:
	var alive: Array[TutorialBubble] = _get_alive_bubbles()
	if alive.is_empty():
		return
	
	var desired_anchor: Vector2 = _compute_clamped_anchor(
		_player.global_position + Vector2(0.0, bubble_height_offset),
		alive.size()
	)
	var follow_t: float = 1.0 - exp(-follow_speed * delta)
	_anchor_pos = _anchor_pos.lerp(desired_anchor, follow_t)
	
	var recenter_t: float = 1.0 - exp(-11.0 * delta)
	for i in range(alive.size()):
		var b: TutorialBubble = alive[i]
		var target_x: float = _get_slot_offset_x(i, alive.size())
		b.slot_offset_x = lerpf(b.slot_offset_x, target_x, recenter_t)
		b.global_position = _anchor_pos + Vector2(b.slot_offset_x, _get_arc_offset_y(b.slot_offset_x))
