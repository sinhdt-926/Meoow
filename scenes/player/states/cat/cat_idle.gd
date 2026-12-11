extends State
class_name CatIdleState

var player: CatPlayer

func enter(_msg: Dictionary = {}) -> void:
	player = actor as CatPlayer
	if player and player.animated_sprite:
		player.animated_sprite.play("idle")
	if player:
		player.velocity.x = 0.0

## Kiểm tra điều kiện di chuyển hoặc rơi khi nhân vật đang đứng yên.
func physics_update(_delta: float) -> void:
	if not player.is_on_floor():
		fsm.transition_to("fall")
		return
	
	var input_x: float = player.get_move_input_x()
	if input_x != 0.0:
		fsm.transition_to("walk")
		return
	
	player.move_and_slide()
