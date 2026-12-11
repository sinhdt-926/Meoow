extends State
class_name CatWalkState

var player: CatPlayer

func enter(_msg: Dictionary = {}) -> void:
	player = actor as CatPlayer
	if player and player.animated_sprite:
		player.animated_sprite.play("walk")

## Cập nhật vận tốc đi bộ, lật sprite theo hướng nhìn, đẩy cuộn len khi va chạm và chuyển trạng thái khi hụt chân/dừng lại.
func physics_update(_delta: float) -> void:
	if not player.is_on_floor():
		fsm.transition_to("fall")
		return
	
	var input_x: float = player.get_move_input_x()
	if input_x == 0.0:
		fsm.transition_to("idle")
		return
	
	player.velocity.x = input_x * player.speed
	player.animated_sprite.flip_h = (input_x < 0.0)
	player.move_and_slide()
	
	for i in player.get_slide_collision_count():
		var col: KinematicCollision2D = player.get_slide_collision(i)
		var collider = col.get_collider()
		if collider is YarnBomb and not collider.is_exploding:
			if abs(col.get_normal().x) > 0.8:
				collider.velocity.x = player.velocity.x * 0.85
