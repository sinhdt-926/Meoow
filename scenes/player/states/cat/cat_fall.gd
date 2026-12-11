extends State
class_name CatFallState

var player: CatPlayer

func enter(_msg: Dictionary = {}) -> void:
	player = actor as CatPlayer
	if player and player.animated_sprite:
		player.animated_sprite.play("idle")

## Áp dụng trọng lực khi rơi, cho phép chỉnh hướng trên không và chuyển sang Idle/Walk khi tiếp đất.
func physics_update(delta: float) -> void:
	player.velocity.y += player.gravity * delta
	if player.velocity.y > player.max_fall_speed:
		player.velocity.y = player.max_fall_speed
	
	var input_x: float = player.get_move_input_x()
	player.velocity.x = input_x * player.speed
	if input_x != 0.0:
		player.animated_sprite.flip_h = (input_x < 0.0)
	
	player.move_and_slide()
	
	if player.is_on_floor():
		if input_x != 0.0:
			fsm.transition_to("walk")
		else:
			fsm.transition_to("idle")
