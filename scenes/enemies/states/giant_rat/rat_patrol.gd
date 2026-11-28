extends State
class_name RatPatrolState

var rat: GiantRat

## Vào trạng thái tuần tra: nếu đang ở ngoài PatrolZone thì tự quay mặt hướng về khu vực tuần tra.
func enter(_msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	if rat == null:
		return
	
	if not rat.is_in_patrol_zone():
		var return_dir: int = 1 if rat.get_patrol_center_x() >= rat.global_position.x else -1
		rat.set_facing(return_dir)
	
	if rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color.WHITE
		rat.animated_sprite.play("patrol")

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	
	if rat.can_see_player():
		fsm.transition_to("telegraph")
		return
	
	var hit_wall: bool = rat.is_hitting_wall(rat.facing_dir)
	var hit_bound: bool = rat.is_beyond_patrol_bound(rat.facing_dir)
	var hit_ledge: bool = rat.stop_at_ledges and rat.is_at_ledge()
	
	if hit_wall or hit_bound or hit_ledge:
		rat.set_facing(-rat.facing_dir)
		fsm.transition_to("idle")
		return
	
	rat.velocity.x = rat.facing_dir * rat.patrol_speed
	rat.move_and_slide()
