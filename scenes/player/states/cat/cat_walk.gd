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
	
	var input_x: float = _get_input_x()
	if input_x == 0.0:
		fsm.transition_to("idle")
		return
	
	if Input.is_key_pressed(KEY_C) or (InputMap.has_action("meow") and Input.is_action_just_pressed("meow")):
		fsm.transition_to("meow")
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

## Lấy hướng nhập từ bàn phím.
func _get_input_x() -> float:
	var x: float = 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	return x
