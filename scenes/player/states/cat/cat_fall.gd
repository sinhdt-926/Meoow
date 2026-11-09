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
	
	var input_x: float = _get_input_x()
	player.velocity.x = input_x * player.speed
	if input_x != 0.0:
		player.animated_sprite.flip_h = (input_x < 0.0)
	
	player.move_and_slide()
	
	if player.is_on_floor():
		if input_x != 0.0:
			fsm.transition_to("walk")
		else:
			fsm.transition_to("idle")

## Lấy hướng nhập từ bàn phím.
func _get_input_x() -> float:
	var x: float = 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	return x
