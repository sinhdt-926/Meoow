extends Area2D
class_name YarnPickup

## Vật phẩm cuộn len thứ 2 đặt trong màn chơi (Stage 1).
## Khi mèo chạm vào sẽ mở khóa vĩnh viễn slot cuộn len thứ 2 (giữ nguyên khi chết/hồi sinh).

signal collected(player: CatPlayer)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _base_sprite_y: float = 0.0
var _collected: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # Layer 2: CatPlayer
	monitoring = true
	monitorable = false
	
	if sprite:
		_base_sprite_y = sprite.position.y
		sprite.play("idle_orange")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	if _collected:
		return
	var t: float = Time.get_ticks_msec() * 0.004
	if sprite:
		sprite.position.y = _base_sprite_y + sin(t) * 2.5
	queue_redraw()


func _draw() -> void:
	if _collected:
		return
	var t: float = Time.get_ticks_msec() * 0.004
	var y_off: float = _base_sprite_y + sin(t) * 2.5
	var pulse: float = 1.0 + 0.12 * sin(t * 1.3)
	draw_circle(Vector2(0.0, y_off), 15.0 * pulse, Color(1.0, 0.65, 0.22, 0.18))
	draw_circle(Vector2(0.0, y_off), 9.0 * pulse, Color(1.0, 0.82, 0.42, 0.24))


func _on_body_entered(body: Node2D) -> void:
	if _collected or not (body is CatPlayer):
		return
	_collected = true
	var player: CatPlayer = body as CatPlayer
	if player.has_method("unlock_second_yarn"):
		player.unlock_second_yarn()
	_spawn_collect_burst()
	collected.emit(player)
	queue_free()


func _spawn_collect_burst() -> void:
	if not get_parent():
		return
	var parent_node: Node = get_parent()
	for i in range(10):
		var p := PickupSpark.new()
		p.z_index = z_index + 2
		var ang: float = (TAU / 10.0) * float(i) + randf_range(-0.2, 0.2)
		p.velocity = Vector2(cos(ang), sin(ang)) * randf_range(38.0, 82.0)
		p.lifetime = randf_range(0.28, 0.48)
		parent_node.add_child(p)
		p.global_position = global_position + Vector2(0.0, _base_sprite_y)


class PickupSpark extends Node2D:
	var velocity: Vector2 = Vector2.ZERO
	var lifetime: float = 0.38
	var _age: float = 0.0
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		velocity = velocity.lerp(Vector2.ZERO, delta * 5.0)
		global_position += velocity * delta
		queue_redraw()
	
	func _draw() -> void:
		var t: float = _age / lifetime
		var a: float = lerpf(1.0, 0.0, t * t)
		var col := Color(1.0, 0.62, 0.18, a) if int(_age * 24.0) % 2 == 0 else Color(1.0, 0.94, 0.68, a)
		draw_rect(Rect2(-1.5, -1.5, 3.0, 3.0), col, true)
