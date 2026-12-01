@tool
extends Area2D
class_name CheckpointLantern

## Điểm hồi sinh (Checkpoint) dạng cột đèn cống ngầm.
## Chỉ duy nhất 1 checkpoint được đánh dấu tại một thời điểm: khi người chơi đi qua,
## toàn bộ checkpoint khác tự động tắt về trạng thái chưa đánh dấu.

signal activated(checkpoint: CheckpointLantern)

## Độ lệch vị trí hồi sinh so với tâm ô 32x32 của cột đèn (đặt trên sàn ngay dưới chân đèn).
@export var spawn_offset: Vector2 = Vector2(0.0, 6.0)

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_active: bool = false
var _glow_alpha: float = 0.0
var _glow_tween: Tween = null


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		if animated_sprite:
			animated_sprite.play("idle_off")
		return
	
	add_to_group("checkpoints")
	collision_layer = 0
	collision_mask = 2 # Layer 2: CatPlayer
	monitoring = true
	monitorable = false
	
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	
	if animated_sprite:
		if not animated_sprite.animation_finished.is_connected(_on_animation_finished):
			animated_sprite.animation_finished.connect(_on_animation_finished)
		animated_sprite.play("idle_off")


func _process(_delta: float) -> void:
	if is_active:
		queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is CatPlayer:
		activate(body as CatPlayer)


## Đánh dấu checkpoint này, tắt mọi checkpoint trước đó và cập nhật điểm hồi sinh cho người chơi.
func activate(player: CatPlayer = null) -> void:
	if is_active:
		if player and player.has_method("set_spawn_position"):
			player.set_spawn_position(global_position + spawn_offset)
		return
	
	for cp in get_tree().get_nodes_in_group("checkpoints"):
		if cp != self and is_instance_valid(cp) and cp.has_method("deactivate"):
			cp.deactivate()
	
	is_active = true
	if player and player.has_method("set_spawn_position"):
		player.set_spawn_position(global_position + spawn_offset)
	
	if animated_sprite:
		animated_sprite.play("activate")
	
	_animate_glow(1.0, 0.28)
	_spawn_spark_burst()
	activated.emit(self)
	queue_redraw()


## Tắt checkpoint về trạng thái chưa đánh dấu khi người chơi đi qua checkpoint khác.
func deactivate() -> void:
	if not is_active:
		return
	is_active = false
	if animated_sprite:
		animated_sprite.play("idle_off")
	_animate_glow(0.0, 0.2)
	queue_redraw()


func _on_animation_finished() -> void:
	if is_active and animated_sprite and animated_sprite.animation == &"activate":
		animated_sprite.play("idle_on")


func _animate_glow(target_alpha: float, duration: float) -> void:
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = create_tween()
	_glow_tween.tween_property(self, "_glow_alpha", target_alpha, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if _glow_alpha <= 0.01:
		return
	# Hào quang ấm dịu quanh lồng đèn (tâm lồng đèn ở y = -27 khi cột đèn đặt trong ô 32x32)
	var center := Vector2(0.0, -27.0)
	var pulse: float = 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.006)
	draw_circle(center, 22.0 * pulse, Color(1.0, 0.80, 0.28, 0.14 * _glow_alpha))
	draw_circle(center, 12.0 * pulse, Color(1.0, 0.90, 0.45, 0.22 * _glow_alpha))


func _spawn_spark_burst() -> void:
	if not get_parent():
		return
	var parent_node: Node = get_parent()
	for i in range(6):
		var spark := CheckpointSpark.new()
		spark.z_index = z_index + 2
		var ang: float = -PI * 0.5 + randf_range(-1.1, 1.1)
		spark.velocity = Vector2(cos(ang), sin(ang)) * randf_range(24.0, 56.0)
		spark.lifetime = randf_range(0.32, 0.55)
		parent_node.add_child(spark)
		spark.global_position = global_position + Vector2(randf_range(-5.0, 5.0), -27.0 + randf_range(-4.0, 4.0))


class CheckpointSpark extends Node2D:
	var velocity: Vector2 = Vector2.ZERO
	var lifetime: float = 0.4
	var _age: float = 0.0
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		velocity.y -= 18.0 * delta
		global_position += velocity * delta
		queue_redraw()
	
	func _draw() -> void:
		var t: float = _age / lifetime
		var a: float = lerpf(0.95, 0.0, t * t)
		var col := Color(1.0, 0.88, 0.42, a) if int(_age * 20.0) % 2 == 0 else Color(1.0, 0.98, 0.85, a)
		draw_rect(Rect2(-1.0, -1.0, 2.0, 2.0), col, true)
