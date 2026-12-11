extends Node2D
class_name TutorialBubble

## Một bong bóng hướng dẫn phím đơn lẻ (hiển thị icon nút bấm bên trong vỏ bong bóng pixel-art).
## Hỗ trợ hiệu ứng nổi bồng bềnh, nhấn mạnh quả đang tới lượt (không làm mờ quả chờ),
## rung nhẹ khi bấm nhầm nút, và hiệu ứng vỡ kèm các giọt hạt pixel.

signal popped(bubble: TutorialBubble)
signal pop_finished(bubble: TutorialBubble)

@export var icon_texture: Texture2D:
	set(value):
		icon_texture = value
		if is_node_ready() and icon_sprite:
			icon_sprite.texture = value

@onready var visual_root: Node2D = $VisualRoot
@onready var icon_sprite: Sprite2D = $VisualRoot/IconSprite
@onready var bubble_sprite: AnimatedSprite2D = $VisualRoot/BubbleSprite

var is_active: bool = false
var is_popped: bool = false
var is_appearing: bool = false
var slot_offset_x: float = 0.0
var bob_phase: float = 0.0

var _time: float = 0.0
var _nudge_timer: float = 0.0
var _nudge_duration: float = 0.24
var _appear_tween: Tween = null


func _ready() -> void:
	if icon_sprite and icon_texture:
		icon_sprite.texture = icon_texture
	if bubble_sprite:
		bubble_sprite.play("idle")
		if not bubble_sprite.animation_finished.is_connected(_on_bubble_anim_finished):
			bubble_sprite.animation_finished.connect(_on_bubble_anim_finished)


## Khởi chạy hiệu ứng bong bóng nổi từ quanh mèo lên vị trí hàng đợi phía trên đầu.
func play_appear(delay: float, duration: float = 0.36) -> void:
	is_appearing = true
	if _appear_tween and _appear_tween.is_valid():
		_appear_tween.kill()
	
	visual_root.scale = Vector2(0.15, 0.15)
	visual_root.position = Vector2(0.0, 22.0)
	modulate.a = 0.0
	
	_appear_tween = create_tween()
	if delay > 0.0:
		_appear_tween.tween_interval(delay)
	_appear_tween.tween_property(self, "modulate:a", 1.0, duration * 0.45)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_appear_tween.parallel().tween_property(visual_root, "position:y", 0.0, duration)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_appear_tween.parallel().tween_property(visual_root, "scale", Vector2.ONE, duration)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_appear_tween.tween_callback(func():
		is_appearing = false
	)


## Đánh dấu bong bóng này đang tới lượt cần bấm (nhấn mạnh bằng nhịp pulse/phóng nhẹ, không làm mờ quả khác).
func set_active(active: bool) -> void:
	is_active = active


## Rung nhẹ khi người chơi bấm nhầm phím chưa tới lượt để thu hút chú ý vào bong bóng đang chờ.
func play_nudge() -> void:
	if is_popped or is_appearing:
		return
	_nudge_timer = _nudge_duration


## Kích hoạt hiệu ứng vỡ bong bóng (tách cố định tại vị trí nổ, chạy frame vỡ và bắn giọt pixel).
func pop() -> void:
	if is_popped:
		return
	is_popped = true
	is_active = false
	
	if _appear_tween and _appear_tween.is_valid():
		_appear_tween.kill()
	is_appearing = false
	
	# Giữ nguyên vị trí thế giới lúc vỡ để animation nổ không bị trượt theo đầu mèo
	var burst_pos: Vector2 = global_position + visual_root.position
	visual_root.position = Vector2.ZERO
	visual_root.scale = Vector2.ONE
	global_position = burst_pos
	
	if icon_sprite:
		var icon_tween: Tween = create_tween().set_parallel(true)
		icon_tween.tween_property(icon_sprite, "scale", Vector2(1.25, 1.25), 0.07)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		icon_tween.tween_property(icon_sprite, "modulate:a", 0.0, 0.07)
	
	if bubble_sprite:
		bubble_sprite.play("pop")
	
	_spawn_pop_droplets(burst_pos)
	popped.emit(self)


func _process(delta: float) -> void:
	if is_popped:
		return
	
	_time += delta
	if is_appearing:
		return
	
	# Chuyển động nổi bồng bềnh; quả đang tới lượt nhấp nhô & pulse sinh động hơn nhẹ
	var bob_speed: float = 4.6 if is_active else 2.6
	var bob_amp: float = 2.4 if is_active else 1.4
	var lift_y: float = -2.2 if is_active else 0.0
	var bob_y: float = sin(_time * bob_speed + bob_phase) * bob_amp + lift_y
	
	var target_scale: float = 1.0
	if is_active:
		target_scale = 1.12 + sin(_time * 6.2) * 0.06
	
	var nudge_x: float = 0.0
	if _nudge_timer > 0.0:
		_nudge_timer = maxf(0.0, _nudge_timer - delta)
		var progress: float = _nudge_timer / _nudge_duration
		nudge_x = sin(progress * TAU * 2.5) * 3.0 * progress
		target_scale += 0.08 * progress
	
	visual_root.position = Vector2(nudge_x, bob_y)
	var cur_s: float = lerpf(visual_root.scale.x, target_scale, 1.0 - exp(-14.0 * delta))
	visual_root.scale = Vector2(cur_s, cur_s)


func _on_bubble_anim_finished() -> void:
	if is_popped and bubble_sprite and bubble_sprite.animation == &"pop":
		pop_finished.emit(self)
		queue_free()


func _spawn_pop_droplets(origin: Vector2) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	
	const DROPLET_COUNT: int = 8
	for i in range(DROPLET_COUNT):
		var drop := BubbleDroplet.new()
		drop.z_index = z_index + 2
		var ang: float = (TAU / float(DROPLET_COUNT)) * float(i) + randf_range(-0.22, 0.22)
		var spd: float = randf_range(34.0, 68.0)
		drop.velocity = Vector2(cos(ang), sin(ang)) * spd
		drop.lifetime = randf_range(0.22, 0.36)
		drop.pixel_size = 2.0 if (i % 2 == 0) else 1.5
		host.add_child(drop)
		drop.global_position = origin + Vector2(cos(ang), sin(ang)) * 5.0


class BubbleDroplet extends Node2D:
	var velocity: Vector2 = Vector2.ZERO
	var lifetime: float = 0.28
	var pixel_size: float = 2.0
	var _age: float = 0.0
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		velocity.y += 90.0 * delta
		velocity = velocity.lerp(Vector2.ZERO, delta * 4.5)
		global_position += velocity * delta
		queue_redraw()
	
	func _draw() -> void:
		var t: float = _age / lifetime
		var a: float = lerpf(0.95, 0.0, t * t)
		var col := Color(0.72, 0.94, 1.0, a) if int(_age * 24.0) % 2 == 0 else Color(1.0, 1.0, 1.0, a)
		var half: float = pixel_size * 0.5
		draw_rect(Rect2(-half, -half, pixel_size, pixel_size), col, true)
