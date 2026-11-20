extends StaticBody2D
class_name BreakableCrate

signal broken

@export var broken_texture: Texture2D = preload("res://assets/Sewers/32x32/props/crate_broken.png")
@export var keep_rubble: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var is_broken: bool = false

func _ready() -> void:
	add_to_group("blast_receivers")
	collision_layer = 1
	collision_mask = 0

## Phá vỡ thùng gỗ khi trúng sóng nổ từ cuộn len.
func on_blast_hit(_blast_origin: Vector2) -> void:
	if is_broken:
		return
	is_broken = true
	
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	
	if sprite and broken_texture:
		sprite.texture = broken_texture
		sprite.z_index = -1
	
	broken.emit()
	
	if not keep_rubble:
		var tween := create_tween()
		tween.tween_interval(0.25)
		tween.tween_property(self, "modulate:a", 0.0, 0.2)
		await tween.finished
		queue_free()

