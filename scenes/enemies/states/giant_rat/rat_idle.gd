extends State
class_name RatIdleState

var rat: GiantRat
var idle_timer: float = 0.0

## Vào trạng thái nghỉ ngắn: phát anim idle và đếm ngược trước khi đi tuần tiếp.
func enter(msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	idle_timer = msg.get("duration", rat.idle_duration if rat else 0.9)
	if rat:
		rat.velocity.x = 0.0
		if rat.animated_sprite:
			rat.animated_sprite.position = rat._base_sprite_pos
			rat.animated_sprite.modulate = Color.WHITE
			rat.animated_sprite.play("idle")

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	rat.velocity.x = move_toward(rat.velocity.x, 0.0, 400.0 * delta)
	rat.move_and_slide()
	
	if rat.can_see_player():
		fsm.transition_to("telegraph")
		return
	
	idle_timer -= delta
	if idle_timer <= 0.0:
		fsm.transition_to("patrol")
