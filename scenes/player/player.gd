extends CharacterBody2D
class_name CatPlayer

@export_group("Movement")
@export var speed: float = 112.0

@export_group("Gravity & Fall")
@export var gravity: float = 480.0
@export var max_fall_speed: float = 290.0

@export_group("Death & Respawn Sequence")
## Nhịp dừng hình + rung nhẹ ngay khoảnh khắc trúng bẫy (Pha 1).
@export_range(0.0, 0.25, 0.01) var death_hitstop_duration: float = 0.07
## Thời gian vòng thiên thần bay nhẹ lên và mờ dần ở cuối anim chết (Pha 1).
@export_range(0.05, 0.8, 0.02) var death_halo_float_duration: float = 0.24
## Độ cao vòng thiên thần trôi lên (pixel).
@export_range(0.0, 32.0, 1.0) var death_halo_float_distance: float = 12.0
## Thời gian 2 mảng đen đóng vào giữa màn hình (Pha 2).
@export_range(0.08, 1.0, 0.02) var curtain_close_duration: float = 0.28
## Thời gian giữ màn hình đen hoàn toàn sau khi reset về Checkpoint (Pha 3).
@export_range(0.0, 0.6, 0.02) var respawn_black_hold_duration: float = 0.12
## Thời gian 2 mảng đen mở ngược ra ngoài (Pha 4).
@export_range(0.08, 1.0, 0.02) var curtain_open_duration: float = 0.28

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox")
@onready var fsm: FSM = _find_fsm()

func _find_fsm() -> FSM:
	for child in get_children():
		if child is FSM:
			return child
	return null

var yarn_scene: PackedScene = preload("res://scenes/player/yarn.tscn")
const SCREEN_CURTAIN_SCENE: PackedScene = preload("res://scenes/ui/screen_curtain.tscn")

const MAX_YARNS: int = 2
const YARN_COOLDOWN_TIME: float = 0.8

## Số slot cuộn len hiện có (bắt đầu với 1 slot; nhặt cuộn len thứ 2 sẽ mở khóa vĩnh viễn thành 2 slot).
@export_range(1, 2, 1) var unlocked_yarns: int = 1

enum SlotState { READY, PLACED, COOLDOWN }
var slot_states: Array[SlotState] = [SlotState.READY, SlotState.READY]
var slot_cooldowns: Array[float] = [0.0, 0.0]
var slot_yarns: Array[YarnBomb] = [null, null]

var active_yarn_queue: Array[YarnBomb] = []

var dash_hsp: float = 0.0
const DASH_FRICTION: float = 840.0
var hit_stop_timer: float = 0.0
var _spawn_position: Vector2 = Vector2.ZERO
var _base_sprite_pos: Vector2 = Vector2(0.0, -6.0)
var _is_dying: bool = false
var _death_tween: Tween = null

## Khóa toàn bộ xử lý điều khiển/FSM trong lúc chạy đoạn animation mở đầu.
var intro_locked: bool = false
## Mở khóa từng phím điều khiển (dùng cho tutorial tuần tự A -> D -> Chuột trái -> Chuột phải).
var can_move_left: bool = true
var can_move_right: bool = true
var can_place_yarn_input: bool = true
var can_detonate_yarn_input: bool = true

signal yarn_status_changed(can_place: bool)
signal yarn_count_changed(current_count: int, max_count: int)
signal yarn_slots_updated(slot_data: Array)
signal second_yarn_unlocked
signal yarn_placed(yarn: YarnBomb)
signal yarn_detonated
## Phát ngay khi nhân vật bắt đầu chết (Pha 1 - Death).
signal died
## Phát đúng lúc màn hình đã đen kín và toàn bộ màn chơi/mèo reset về Checkpoint (Pha 3 - Respawn).
signal respawn_reset
## Phát khi màn hình mở hoàn toàn và người chơi lấy lại quyền điều khiển (sau Pha 4 - Opening).
signal respawn_completed

## Thiết lập va chạm sàn và phát trạng thái slot ban đầu.
func _ready() -> void:
	collision_layer = 2
	collision_mask = 5
	floor_stop_on_slope = true
	floor_snap_length = 6.0
	floor_constant_speed = true
	_spawn_position = global_position
	if animated_sprite:
		_base_sprite_pos = animated_sprite.position
	if hurtbox:
		hurtbox.body_entered.connect(_on_hurtbox_body_entered)
	_emit_yarn_status()

func _on_hurtbox_body_entered(_body: Node2D) -> void:
	die()

func is_dying() -> bool:
	return _is_dying

## Cập nhật điểm hồi sinh mới khi người chơi đi qua Checkpoint.
func set_spawn_position(pos: Vector2) -> void:
	_spawn_position = pos

## Mở khóa vĩnh viễn slot cuộn len thứ 2 (giữ nguyên qua các lần chết/hồi sinh).
func unlock_second_yarn() -> void:
	if unlocked_yarns >= MAX_YARNS:
		return
	unlocked_yarns = MAX_YARNS
	slot_states[1] = SlotState.READY
	slot_cooldowns[1] = 0.0
	slot_yarns[1] = null
	second_yarn_unlocked.emit()
	_emit_yarn_status()

## Kích hoạt chu trình chết 4 giai đoạn: Death -> Closing -> Respawn -> Opening.
func die() -> void:
	if _is_dying or intro_locked:
		return
	_is_dying = true
	velocity = Vector2.ZERO
	dash_hsp = 0.0
	hit_stop_timer = 0.0
	
	# Tắt va chạm và hurtbox ngay để tránh kích hoạt chết lặp hoặc bị đẩy trong lúc diễn anim chết
	if hurtbox:
		hurtbox.set_deferred("monitoring", false)
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	
	died.emit()
	call_deferred("_run_death_sequence")

## Chạy tuần tự 4 giai đoạn: 1. Death -> 2. Closing -> 3. Respawn -> 4. Opening.
func _run_death_sequence() -> void:
	if not is_inside_tree():
		return
	
	# --- GIAI ĐOẠN 1: DEATH (hitstop + rung nhẹ -> anim die -> vòng thiên thần bay lên) ---
	await _play_death_animation()
	if not is_inside_tree():
		return
	
	# --- GIAI ĐOẠN 2: CLOSING (hai mảng đen khép từ mép trên/dưới vào giữa che kín màn hình) ---
	var curtain: ScreenCurtain = _get_or_create_screen_curtain()
	if curtain:
		await curtain.close_curtain(curtain_close_duration)
		if not is_inside_tree():
			return
	
	# --- GIAI ĐOẠN 3: RESPAWN (màn hình đen kín -> reset tại chỗ về Checkpoint + snap camera) ---
	reset_player(_spawn_position, true)
	if respawn_black_hold_duration > 0.0:
		await get_tree().create_timer(respawn_black_hold_duration).timeout
		if not is_inside_tree():
			return
	
	# --- GIAI ĐOẠN 4: OPENING (hai mảng đen mở ngược ra ngoài -> trả lại quyền điều khiển ở 100%) ---
	if curtain:
		await curtain.open_curtain(curtain_open_duration)
		if not is_inside_tree():
			return
	
	_is_dying = false
	if hurtbox:
		hurtbox.monitoring = true
	respawn_completed.emit()

func _play_death_animation() -> void:
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	
	if animated_sprite == null:
		return
	
	animated_sprite.position = _base_sprite_pos
	animated_sprite.scale = Vector2.ONE
	animated_sprite.modulate = Color.WHITE
	
	var has_die_anim: bool = animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(&"die")
	if has_die_anim:
		animated_sprite.animation = &"die"
		animated_sprite.frame = 0
		animated_sprite.stop()
	
	# 1a. Hitstop ngắn + rung ngang nhẹ tạo cảm giác trúng bẫy rõ ràng
	if death_hitstop_duration > 0.0:
		animated_sprite.scale = Vector2(1.16, 0.86)
		var step_t: float = death_hitstop_duration * 0.25
		_death_tween = create_tween()
		_death_tween.tween_property(animated_sprite, "position:x", _base_sprite_pos.x + 2.5, step_t)
		_death_tween.tween_property(animated_sprite, "position:x", _base_sprite_pos.x - 2.5, step_t)
		_death_tween.tween_property(animated_sprite, "position:x", _base_sprite_pos.x + 1.5, step_t)
		_death_tween.tween_property(animated_sprite, "position:x", _base_sprite_pos.x, step_t)
		_death_tween.parallel().tween_property(animated_sprite, "scale", Vector2.ONE, step_t)
		await _death_tween.finished
		if not is_inside_tree():
			return
	
	animated_sprite.position = _base_sprite_pos
	animated_sprite.scale = Vector2.ONE
	
	# 1b. Chạy 4 frame chết (:o -> bẹp dí -> bùm khói -> vòng thiên thần)
	if has_die_anim:
		animated_sprite.play("die")
		await animated_sprite.animation_finished
		if not is_inside_tree():
			return
	
	# 1c. Vòng thiên thần vàng từ từ bay nhẹ lên trên và mờ dần
	if death_halo_float_duration > 0.0:
		_death_tween = create_tween().set_parallel(true)
		_death_tween.tween_property(
			animated_sprite,
			"position:y",
			_base_sprite_pos.y - death_halo_float_distance,
			death_halo_float_duration
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(
			animated_sprite,
			"modulate:a",
			0.0,
			death_halo_float_duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _death_tween.finished

func _get_or_create_screen_curtain() -> ScreenCurtain:
	var existing: Node = get_tree().get_first_node_in_group("screen_curtain")
	if existing is ScreenCurtain and is_instance_valid(existing):
		return existing as ScreenCurtain
	
	var curtain: ScreenCurtain = SCREEN_CURTAIN_SCENE.instantiate()
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_parent()
	if host:
		host.add_child(curtain)
	return curtain

func _snap_room_camera() -> void:
	var vp: Viewport = get_viewport()
	if vp:
		var active_cam: Camera2D = vp.get_camera_2d()
		if active_cam and active_cam.has_method("snap_to_target"):
			active_cam.snap_to_target()
			return
	if get_parent():
		var sibling_cam: Node = get_parent().get_node_or_null("Camera2D")
		if sibling_cam and sibling_cam.has_method("snap_to_target"):
			sibling_cam.snap_to_target()

## Tạm dừng xử lý vật lý trong một khoảng thời gian ngắn để tạo hiệu ứng dừng hình khi va chạm/nổ.
func apply_hit_stop(duration: float = 8.0 / 60.0) -> void:
	hit_stop_timer = duration

## Kiểm tra va chạm theo phương ngang với tường địa hình (không tính các thực thể CharacterBody2D).
func is_on_terrain_wall() -> bool:
	for i in get_slide_collision_count():
		var col: KinematicCollision2D = get_slide_collision(i)
		if abs(col.get_normal().x) > 0.8:
			var collider = col.get_collider()
			if not (collider is CharacterBody2D):
				return true
	return false

## Xử lý bộ đếm dừng hình (HitStop) và hồi chiêu các slot len; logic di chuyển do FSM đảm nhiệm.
func _physics_process(delta: float) -> void:
	if _is_dying:
		return
	if hit_stop_timer > 0.0:
		hit_stop_timer -= delta
		return
	
	var cooldown_updated: bool = false
	for i in range(unlocked_yarns):
		if slot_states[i] == SlotState.COOLDOWN:
			slot_cooldowns[i] -= delta
			cooldown_updated = true
			if slot_cooldowns[i] <= 0.0:
				slot_cooldowns[i] = 0.0
				slot_states[i] = SlotState.READY
				cooldown_updated = true
	
	if cooldown_updated:
		_emit_yarn_status()

## Bật hoặc tắt nhanh toàn bộ 4 phím điều khiển của nhân vật.
func set_all_controls_enabled(enabled: bool) -> void:
	can_move_left = enabled
	can_move_right = enabled
	can_place_yarn_input = enabled
	can_detonate_yarn_input = enabled

## Trả về hướng di chuyển ngang theo 2 phím A / D (tôn trọng khóa intro, khóa chết và khóa từng phím).
func get_move_input_x() -> float:
	if intro_locked or _is_dying:
		return 0.0
	var x: float = 0.0
	if can_move_left and Input.is_action_pressed("move_left"):
		x -= 1.0
	if can_move_right and Input.is_action_pressed("move_right"):
		x += 1.0
	return x

## Bắt sự kiện chuột để kích hoạt đặt len (Chuột trái) hoặc kích nổ (Chuột phải).
func _input(event: InputEvent) -> void:
	if intro_locked or _is_dying:
		return
	
	if can_place_yarn_input and event.is_action_pressed("place_yarn"):
		place_yarn()
		return
	
	if can_detonate_yarn_input and event.is_action_pressed("detonate_yarn"):
		detonate_yarn()

## Kiểm tra xem nhân vật có đủ điều kiện đứng trên sàn hoặc đứng trên đỉnh một cuộn len khác để đặt len hay không.
func can_place_yarn() -> bool:
	if is_on_floor():
		return true
	
	for yarn in get_tree().get_nodes_in_group("yarn_bombs"):
		if is_instance_valid(yarn) and not yarn.is_exploding:
			var diff: Vector2 = global_position - yarn.global_position
			if diff.y >= -24.0 and diff.y <= -10.0 and abs(diff.x) <= 19.5:
				return true
	return false

## Khởi tạo quả len mới dưới chân, nâng nhân vật lên 1 ô và đưa quả len vào hàng đợi FIFO.
func place_yarn() -> void:
	if not can_place_yarn():
		return
	
	var target_slot: int = -1
	for i in range(unlocked_yarns):
		if slot_states[i] == SlotState.READY:
			target_slot = i
			break
	
	if target_slot == -1:
		return
	
	var space_state = get_world_2d().direct_space_state
	var ceiling_query = PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0.0, -26.0))
	var exclude_list: Array[RID] = [get_rid()]
	for y in get_tree().get_nodes_in_group("yarn_bombs"):
		if is_instance_valid(y):
			exclude_list.append(y.get_rid())
	ceiling_query.exclude = exclude_list
	var ceiling_hit = space_state.intersect_ray(ceiling_query)
	if not ceiling_hit.is_empty():
		return
	
	var surface_y: float = global_position.y + 10.0
	for y in get_tree().get_nodes_in_group("yarn_bombs"):
		if is_instance_valid(y) and not y.is_exploding:
			var diff: Vector2 = global_position - y.global_position
			if diff.y >= -24.0 and diff.y <= -10.0 and abs(diff.x) <= 19.5:
				surface_y = y.global_position.y - 8.0
				break
	
	var spawn_pos: Vector2 = Vector2(global_position.x, surface_y - 8.0)
	var yarn: YarnBomb = yarn_scene.instantiate()
	yarn.global_position = spawn_pos
	yarn.owner_player = self
	get_parent().add_child(yarn)
	
	yarn.velocity = Vector2.ZERO
	yarn.dash_hsp = 0.0
	global_position.y = spawn_pos.y - 18.0
	velocity = Vector2.ZERO
	dash_hsp = 0.0
	
	slot_states[target_slot] = SlotState.PLACED
	slot_yarns[target_slot] = yarn
	active_yarn_queue.append(yarn)
	_update_yarn_badges()
	
	yarn.exploded.connect(_on_yarn_exploded.bind(yarn))
	yarn_placed.emit(yarn)
	_emit_yarn_status()

## Kích nổ quả len được đặt sớm nhất theo quy tắc FIFO và chuyển slot tương ứng sang trạng thái hồi chiêu.
func detonate_yarn() -> void:
	if active_yarn_queue.is_empty():
		return
	
	var yarn_to_detonate: YarnBomb = active_yarn_queue[0]
	if not is_instance_valid(yarn_to_detonate):
		active_yarn_queue.remove_at(0)
		return
	
	for i in range(MAX_YARNS):
		if slot_yarns[i] == yarn_to_detonate:
			slot_states[i] = SlotState.COOLDOWN
			slot_cooldowns[i] = YARN_COOLDOWN_TIME
			slot_yarns[i] = null
			break
	
	active_yarn_queue.remove_at(0)
	_update_yarn_badges()
	_emit_yarn_status()
	
	yarn_to_detonate.detonate()
	yarn_detonated.emit()

## Xử lý dọn dẹp hàng đợi và slot khi một quả len kết thúc vụ nổ.
func _on_yarn_exploded(yarn: YarnBomb) -> void:
	if yarn in active_yarn_queue:
		active_yarn_queue.erase(yarn)
		_update_yarn_badges()
	
	for i in range(MAX_YARNS):
		if slot_yarns[i] == yarn:
			slot_states[i] = SlotState.COOLDOWN
			slot_cooldowns[i] = YARN_COOLDOWN_TIME
			slot_yarns[i] = null
			_emit_yarn_status()
			break

## Cập nhật lại số thứ tự hiển thị của các quả len đang có trên bản đồ theo thứ tự hàng đợi.
func _update_yarn_badges() -> void:
	for idx in range(active_yarn_queue.size()):
		var y = active_yarn_queue[idx]
		if is_instance_valid(y):
			y.set_order(idx + 1)

## Áp dụng xung lực nổ và chuyển FSM sang trạng thái Launched (kể cả khi đang bay trên không).
func apply_knockback(force: Vector2) -> void:
	if _is_dying or intro_locked:
		return
	velocity = force
	if abs(force.x) > 0.0 and force.y == 0.0:
		dash_hsp = force.x
	else:
		dash_hsp = 0.0
	
	if fsm and fsm.states.has("launched"):
		fsm.transition_to("launched", {"force": force})

## Đặt lại trạng thái nhân vật về vị trí chỉ định, xóa toàn bộ len, phục hồi màn chơi và đưa FSM về Idle.
## Khi keep_locked = true (Pha 3 Respawn dưới màn đen), giữ khóa điều khiển/hurtbox cho tới khi Pha 4 mở xong.
func reset_player(target_pos: Vector2, keep_locked: bool = false) -> void:
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	
	_is_dying = keep_locked
	global_position = target_pos
	velocity = Vector2.ZERO
	dash_hsp = 0.0
	hit_stop_timer = 0.0
	
	if collision_shape:
		collision_shape.disabled = false
	if hurtbox:
		hurtbox.monitoring = not keep_locked
	if animated_sprite:
		animated_sprite.position = _base_sprite_pos
		animated_sprite.scale = Vector2.ONE
		animated_sprite.modulate = Color.WHITE
		animated_sprite.visible = true
		animated_sprite.play("idle")
	
	active_yarn_queue.clear()
	for i in range(MAX_YARNS):
		if is_instance_valid(slot_yarns[i]):
			slot_yarns[i].queue_free()
		slot_yarns[i] = null
		slot_states[i] = SlotState.READY
		slot_cooldowns[i] = 0.0
	
	var extra_yarns: Array = get_tree().get_nodes_in_group("yarn_bombs")
	for y in extra_yarns:
		if is_instance_valid(y):
			y.queue_free()
	
	get_tree().call_group("resettable_crates", "reset_crate")
	respawn_reset.emit()
	_snap_room_camera()
	
	if fsm:
		fsm.transition_to("idle")
	
	_emit_yarn_status()

## Phát các tín hiệu cập nhật trạng thái slot, số lượng len và khả năng đặt len cho giao diện người dùng.
func _emit_yarn_status() -> void:
	var placed_count: int = active_yarn_queue.size()
	var ready_count: int = 0
	var slot_info: Array = []
	
	for i in range(unlocked_yarns):
		slot_info.append({
			"slot": i + 1,
			"state": slot_states[i],
			"cooldown": slot_cooldowns[i]
		})
		if slot_states[i] == SlotState.READY:
			ready_count += 1
	
	yarn_count_changed.emit(placed_count, unlocked_yarns)
	yarn_status_changed.emit(ready_count > 0 and can_place_yarn())
	yarn_slots_updated.emit(slot_info)
