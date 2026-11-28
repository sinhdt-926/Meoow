extends State
class_name RatDieState

var rat: GiantRat

## Vô hiệu hóa sát thương va chạm với người chơi, bật nhẹ lên rồi chạy animation gục ngã.
func enter(_msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	if rat == null:
		return
	
	# Tắt Layer 4 (8) để xác chuột không còn giết CatPlayer, vẫn giữ Mask 1 để nằm trên sàn.
	rat.set_deferred("collision_layer", 0)
	rat.velocity = Vector2(-rat.facing_dir * 45.0, -110.0)
	
	if rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color.WHITE
		rat.animated_sprite.play("die")

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	rat.velocity.x = move_toward(rat.velocity.x, 0.0, 260.0 * delta)
	rat.move_and_slide()
