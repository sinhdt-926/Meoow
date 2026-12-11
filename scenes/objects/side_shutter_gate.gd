@tool
extends StaticBody2D
class_name SideShutterGate

## Cửa sập công nghiệp góc nhìn side-view (trượt dọc thu gọn vào hộp trần).
## Phù hợp lắp chắn lối ra cao 2 ô (64px) và mở theo tín hiệu từ RatWallSwitch.

signal opened
signal closed
signal countdown_updated(remaining: float, total: float)

const SLAB_TEXTURE_HEIGHT: float = 64.0
const PEEK_HEIGHT_WHEN_OPEN: float = 7.0

@export_group("Gate Dimensions")
## Chiều cao thông thủy của ô cửa (mặc định 64px = 2 ô gạch 32x32).
@export_range(32.0, 128.0, 8.0) var gate_height: float = 64.0:
	set(value):
		gate_height = value
		_apply_visual_layout()
		queue_redraw()

## Độ dày hộp va chạm của cánh cửa sắt (góc nhìn ngang).
@export_range(10.0, 24.0, 2.0) var gate_thickness: float = 14.0:
	set(value):
		gate_thickness = value
		_apply_visual_layout()

@export_group("Timing & Behavior")
## Nếu bật, cửa sẽ tự sập đóng lại sau `open_duration` giây.
@export var timed_close: bool = true
## Thời gian cửa giữ mở (giây) khi kích hoạt ở chế độ hẹn giờ.
@export_range(0.5, 20.0, 0.1) var open_duration: float = 3.5
## Thời gian cảnh báo nhấp nháy đỏ/trắng trước khi cửa sập xuống.
@export_range(0.2, 2.0, 0.05) var warning_time: float = 0.85
## Tốc độ trượt lên khi mở và sập xuống khi đóng.
@export_range(0.05, 0.8, 0.02) var open_slide_time: float = 0.18
@export_range(0.05, 0.6, 0.02) var close_slam_time: float = 0.12
## Nếu bật, mèo kẹt đúng giữa cửa lúc sập sẽ chết; nếu tắt, cửa đẩy nhẹ mèo ra phía gần nhất.
@export var crush_player_on_close: bool = false
## Tự đóng lại khi người chơi chết/reset phòng.
@export var reset_on_player_death: bool = true

@export_group("VFX")
@export var smoke_texture: Texture2D = preload("res://assets/Sewers/32x32/animations/fx/smoke.png")

@onready var sill_sprite: Sprite2D = get_node_or_null("SillSprite")
@onready var slab_sprite: Sprite2D = get_node_or_null("SlabSprite")
@onready var housing_sprite: Sprite2D = get_node_or_null("HousingSprite")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

var is_open: bool = false
var _open_progress: float = 0.0 # 0.0 = đóng kín, 1.0 = mở hết
var _remaining_time: float = 0.0
var _slide_tween: Tween = null
var _slam_shake_timer: float = 0.0


func _ready() -> void:
	_apply_visual_layout()
	if Engine.is_editor_hint():
		set_physics_process(false)
		queue_redraw()
		return
	
	add_to_group("resettable_mechanisms")
	collision_layer = 1
	collision_mask = 0
	set_physics_process(true)
	
	if reset_on_player_death:
		call_deferred("_connect_player_reset")
	
	queue_redraw()


func _connect_player_reset() -> void:
	var root: Node = get_tree().current_scene
	if not root:
		return
	var player: CatPlayer = _find_player_recursive(root)
	if player and not player.respawn_reset.is_connected(_on_player_respawn_reset):
		player.respawn_reset.connect(_on_player_respawn_reset)


func _on_player_respawn_reset() -> void:
	reset_mechanism()


func _find_player_recursive(node: Node) -> CatPlayer:
	if node is CatPlayer:
		return node
	for child in node.get_children():
		var found: CatPlayer = _find_player_recursive(child)
		if found:
			return found
	return null


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	
	var needs_redraw: bool = false
	
	if _slam_shake_timer > 0.0:
		_slam_shake_timer = maxf(0.0, _slam_shake_timer - delta)
		_apply_visual_layout()
		needs_redraw = true
	
	if is_open and timed_close:
		_remaining_time = maxf(0.0, _remaining_time - delta)
		countdown_updated.emit(_remaining_time, open_duration)
		if _remaining_time <= warning_time:
			_apply_visual_layout()
		needs_redraw = true
		
		if _remaining_time <= 0.0:
			close_gate()
	
	if needs_redraw:
		queue_redraw()


## Mở cửa sập (hoặc gia hạn thời gian mở nếu cửa đang mở sẵn).
func open_gate(custom_duration: float = -1.0) -> void:
	var duration: float = open_duration if custom_duration <= 0.0 else custom_duration
	var was_open: bool = is_open
	is_open = true
	if timed_close:
		_remaining_time = duration
		countdown_updated.emit(_remaining_time, duration)
	
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	
	_kill_tween()
	_slide_tween = create_tween()
	_slide_tween.tween_method(_set_open_progress, _open_progress, 1.0, open_slide_time)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	if not was_open:
		_spawn_steam_burst(Vector2(0.0, -gate_height * 0.5 + 8.0), 4)
		opened.emit()
	
	queue_redraw()


## Đóng sập cửa xuống sàn (có kiểm tra đẩy/nghiền đối tượng đứng ngay dưới cánh cửa).
func close_gate(instant: bool = false) -> void:
	var was_open: bool = is_open
	is_open = false
	_remaining_time = 0.0
	_kill_tween()
	
	if instant:
		_set_open_progress(0.0)
		if collision_shape:
			collision_shape.set_deferred("disabled", false)
		if was_open:
			closed.emit()
		queue_redraw()
		return
	
	_slide_tween = create_tween()
	_slide_tween.tween_method(_set_open_progress, _open_progress, 0.0, close_slam_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slide_tween.finished.connect(_on_slam_finished)
	queue_redraw()


func _on_slam_finished() -> void:
	_handle_close_overlap()
	if collision_shape:
		collision_shape.disabled = false
	_slam_shake_timer = 0.14
	_spawn_steam_burst(Vector2(0.0, gate_height * 0.5 - 2.0), 5)
	closed.emit()
	queue_redraw()


## Tránh kẹt mèo/len bên trong collider khi cửa sập đóng.
func _handle_close_overlap() -> void:
	if not is_inside_tree():
		return
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if not space_state:
		return
	
	var query := PhysicsShapeQueryParameters2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(gate_thickness + 4.0, gate_height - 4.0)
	query.shape = box
	query.transform = global_transform
	query.collision_mask = 2 | 4 # Layer 2: Player, Layer 3: YarnBomb
	query.collide_with_bodies = true
	query.collide_with_areas = false
	
	var hits: Array[Dictionary] = space_state.intersect_shape(query, 8)
	for hit in hits:
		var collider = hit.get("collider")
		if not is_instance_valid(collider):
			continue
		if collider is CatPlayer:
			if crush_player_on_close:
				collider.die()
			else:
				var push_dir: float = 1.0 if collider.global_position.x >= global_position.x else -1.0
				collider.global_position.x = global_position.x + push_dir * (gate_thickness * 0.5 + 14.0)
		elif collider is YarnBomb:
			if collider.has_method("cancel_by_crush"):
				collider.cancel_by_crush()


## Reset cửa về trạng thái đóng kín ban đầu (khi mèo chết hoặc bấm phím R).
func reset_mechanism() -> void:
	_slam_shake_timer = 0.0
	close_gate(true)


func _kill_tween() -> void:
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	_slide_tween = null


func _set_open_progress(val: float) -> void:
	_open_progress = clampf(val, 0.0, 1.0)
	_apply_visual_layout()


func _apply_visual_layout() -> void:
	var half_h: float = gate_height * 0.5
	var top_y: float = -half_h
	var bottom_y: float = half_h
	
	var shake_x: float = 0.0
	if not Engine.is_editor_hint() and _slam_shake_timer > 0.0:
		shake_x = sin(Time.get_ticks_msec() * 0.09) * 1.5
	
	# Rung nhẹ mép cửa sắt khi chuẩn bị sập ở 0.45s cuối
	var warning_jitter_y: float = 0.0
	if not Engine.is_editor_hint() and is_open and timed_close and _remaining_time <= minf(0.45, warning_time):
		warning_jitter_y = absf(sin(Time.get_ticks_msec() * 0.045)) * 2.5
	
	if housing_sprite:
		housing_sprite.position = Vector2(shake_x * 0.5, top_y + 2.0)
	
	if sill_sprite:
		sill_sprite.position = Vector2(0.0, bottom_y - 3.0)
	
	if slab_sprite:
		var slot_bottom_y: float = top_y + 8.0
		var full_span: float = maxf(PEEK_HEIGHT_WHEN_OPEN, bottom_y - slot_bottom_y)
		var visible_h: float = lerpf(full_span, PEEK_HEIGHT_WHEN_OPEN, _open_progress) + warning_jitter_y
		visible_h = clampf(visible_h, PEEK_HEIGHT_WHEN_OPEN, full_span)
		
		var scale_y: float = 1.0
		var region_h: float = visible_h
		if full_span > SLAB_TEXTURE_HEIGHT:
			scale_y = full_span / SLAB_TEXTURE_HEIGHT
			region_h = clampf(visible_h / scale_y, 4.0, SLAB_TEXTURE_HEIGHT)
		else:
			region_h = clampf(visible_h, 4.0, SLAB_TEXTURE_HEIGHT)
		
		slab_sprite.centered = false
		slab_sprite.region_enabled = true
		slab_sprite.region_rect = Rect2(0.0, SLAB_TEXTURE_HEIGHT - region_h, 16.0, region_h)
		slab_sprite.scale = Vector2(1.0, scale_y)
		slab_sprite.position = Vector2(-8.0 + shake_x, slot_bottom_y)
	
	if collision_shape and collision_shape.shape is RectangleShape2D:
		(collision_shape.shape as RectangleShape2D).size = Vector2(gate_thickness, gate_height)
		collision_shape.position = Vector2.ZERO


func _draw() -> void:
	var half_h: float = gate_height * 0.5
	var top_y: float = -half_h
	
	# Vẽ khung đèn báo & thanh đếm ngược ngay trên mặt hộp trần (Housing)
	var bar_rect := Rect2(-10.0, top_y - 1.0, 20.0, 4.0)
	draw_rect(Rect2(bar_rect.position - Vector2(1, 1), bar_rect.size + Vector2(2, 2)), Color(0.08, 0.06, 0.09, 0.95), true)
	draw_rect(bar_rect, Color(0.16, 0.14, 0.18, 1.0), true)
	
	if Engine.is_editor_hint() or not is_open:
		# Đóng: đèn đỏ nổi bật báo hiệu cửa đang khóa
		var led_col := Color(0.92, 0.25, 0.22, 1.0)
		draw_rect(Rect2(-3.0, top_y, 6.0, 2.0), led_col, true)
		draw_rect(Rect2(-1.0, top_y, 2.0, 2.0), Color(1.0, 0.72, 0.62, 1.0), true)
		return
	
	if not timed_close:
		# Mở vĩnh viễn: sáng xanh lá đều
		draw_rect(Rect2(-9.0, top_y, 18.0, 2.0), Color(0.28, 0.92, 0.48, 1.0), true)
		return
	
	# Mở hẹn giờ: thanh tiến độ rút ngắn dần + chớp cảnh báo ở giai đoạn cuối
	var ratio: float = clampf(_remaining_time / maxf(0.01, open_duration), 0.0, 1.0)
	var in_warning: bool = _remaining_time <= warning_time
	var fill_col: Color = Color(0.28, 0.92, 0.48, 1.0)
	if in_warning:
		var pulse: bool = sin(Time.get_ticks_msec() * 0.032) >= 0.0
		fill_col = Color(1.0, 0.95, 0.85, 1.0) if pulse else Color(1.0, 0.30, 0.24, 1.0)
	elif ratio < 0.45:
		fill_col = Color(0.98, 0.80, 0.28, 1.0)
	
	var fill_w: float = maxf(1.0, round(18.0 * ratio))
	draw_rect(Rect2(-9.0, top_y, fill_w, 2.0), fill_col, true)


func _spawn_steam_burst(local_origin: Vector2, count: int) -> void:
	if not get_parent():
		return
	var parent_node: Node = get_parent()
	for i in range(count):
		var puff := GateDustPuff.new()
		if smoke_texture:
			puff.texture = smoke_texture
			puff.hframes = 6
			puff.frame = i % 6
			puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		puff.z_index = z_index + 2
		var dir_x: float = -1.0 if (i % 2 == 0) else 1.0
		puff.velocity = Vector2(dir_x * randf_range(22.0, 52.0), randf_range(-18.0, -4.0))
		puff.base_scale = randf_range(0.32, 0.48)
		puff.lifetime = randf_range(0.22, 0.36)
		parent_node.add_child(puff)
		puff.global_position = global_position + local_origin + Vector2(randf_range(-6.0, 6.0), 0.0)


class GateDustPuff extends Sprite2D:
	var velocity: Vector2 = Vector2.ZERO
	var base_scale: float = 0.4
	var lifetime: float = 0.3
	var _age: float = 0.0
	
	func _ready() -> void:
		scale = Vector2.ONE * (base_scale * 0.55)
		modulate = Color(0.86, 0.88, 0.92, 0.78)
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		var t: float = _age / lifetime
		velocity = velocity.lerp(Vector2(0.0, -10.0), delta * 6.0)
		global_position += velocity * delta
		scale = Vector2.ONE * lerpf(base_scale * 0.55, base_scale * 1.25, t)
		modulate.a = lerpf(0.78, 0.0, t * t)
