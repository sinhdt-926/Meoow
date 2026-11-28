extends State
class_name RatStunnedState

var rat: GiantRat
var timer: float = 0.0

## Vào trạng thái choáng sau khi đâm tường: bật nảy nhẹ ngược hướng húc và lặp anim xoay sao.
func enter(msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	if rat == null:
		return
	
	timer = rat.stun_duration
	var crash_dir: int = msg.get("crash_dir", rat.facing_dir)
	rat.velocity.x = -crash_dir * 75.0
	
	if rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color.WHITE
		rat.animated_sprite.play("stunned")

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	rat.velocity.x = move_toward(rat.velocity.x, 0.0, 320.0 * delta)
	rat.move_and_slide()
	
	timer -= delta
	if timer <= 0.0:
		# Sau khi hồi tỉnh, nếu ở ngoài PatrolZone thì hướng về tâm PatrolZone, còn không thì quay rời tường.
		if not rat.is_in_patrol_zone():
			var return_dir: int = 1 if rat.get_patrol_center_x() >= rat.global_position.x else -1
			rat.set_facing(return_dir)
		else:
			rat.set_facing(-rat.facing_dir)
		fsm.transition_to("patrol")
