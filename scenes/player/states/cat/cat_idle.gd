extends State
class_name CatIdleState

var player: CatPlayer

func enter(_msg: Dictionary = {}) -> void:
	player = actor as CatPlayer
	if player and player.animated_sprite:
		player.animated_sprite.play("idle")
	if player:
		player.velocity.x = 0.0

## Kiểm tra điều kiện di chuyển, rơi hoặc phát tiếng meo khi nhân vật đang đứng yên.
func physics_update(_delta: float) -> void:
	if not player.is_on_floor():
		fsm.transition_to("fall")
		return
	
	var input_x: float = _get_input_x()
	if input_x != 0.0:
		fsm.transition_to("walk")
		return
	
	if Input.is_key_pressed(KEY_C) or (InputMap.has_action("meow") and Input.is_action_just_pressed("meow")):
		fsm.transition_to("meow")
		return
	
	player.move_and_slide()

## Lấy hướng nhập từ bàn phím (Trái: -1, Phải: 1, Không nhấn: 0).
func _get_input_x() -> float:
	var x: float = 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	return x
