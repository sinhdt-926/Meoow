extends State
class_name RatChargeState

var rat: GiantRat
var charge_dir: int = -1
var charge_timer: float = 0.0

## Bắt đầu lao húc toàn lực theo 1 hướng cố định (chỉ bật sát thương Layer 4 trong lúc húc).
func enter(msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	if rat == null:
		return
	
	rat.collision_layer = 8
	charge_dir = msg.get("dir", rat.facing_dir)
	charge_timer = rat.max_charge_duration
	rat.set_facing(charge_dir)
	if rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color.WHITE
		rat.animated_sprite.play("charge")

func exit() -> void:
	if rat:
		rat.set_deferred("collision_layer", 0)

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	rat.velocity.x = charge_dir * rat.charge_speed
	rat.move_and_slide()
	
	# Chỉ khi đâm trúng tường thật (hoặc công tắc tường) mới vào trạng thái Choáng.
	if rat.is_hitting_wall(charge_dir):
		var wall_collider: Object = rat.get_wall_hit_collider(charge_dir)
		if wall_collider and wall_collider.has_method("on_rat_charge_hit"):
			wall_collider.on_rat_charge_hit(rat, charge_dir)
		rat.apply_hit_stop(6.0 / 60.0)
		fsm.transition_to("stunned", {"crash_dir": charge_dir})
		return
	
	charge_timer -= delta
	# Nếu lao vượt quá giới hạn cho phép ngoài PatrolZone (khi không có tường) hoặc hết thời gian húc -> quay về PatrolZone.
	if rat.is_too_far_from_patrol(charge_dir) or charge_timer <= 0.0:
		rat.start_leash_cooldown()
		fsm.transition_to("patrol")
		return
