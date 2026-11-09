extends State
class_name CatMeowState

var player: CatPlayer
var meow_timer: float = 0.0
const MEOW_DURATION: float = 0.3

func enter(_msg: Dictionary = {}) -> void:
	player = actor as CatPlayer
	meow_timer = MEOW_DURATION
	if player:
		player.velocity.x = 0.0
		if player.animated_sprite:
			player.animated_sprite.play("idle")
		if player.has_signal("meow_emitted"):
			player.emit_signal("meow_emitted", player.global_position)

## Đếm ngược thời gian phát tiếng meo và tự động chuyển về trạng thái Idle khi hoàn tất.
func physics_update(delta: float) -> void:
	if not player.is_on_floor():
		player.velocity.y += player.gravity * delta
		if player.velocity.y > player.max_fall_speed:
			player.velocity.y = player.max_fall_speed
	
	player.move_and_slide()
	
	meow_timer -= delta
	if meow_timer <= 0.0:
		if player.is_on_floor():
			fsm.transition_to("idle")
		else:
			fsm.transition_to("fall")
