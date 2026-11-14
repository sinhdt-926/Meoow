extends State
class_name YarnPlacedState

var yarn: YarnBomb

func enter(_msg: Dictionary = {}) -> void:
	yarn = actor as YarnBomb
	yarn.update_visual_order()

## Xử lý vật lý: kéo theo người chơi trên nóc, trọng lực, ma sát sàn, bay ngang và đẩy thực thể phía trước.
func physics_update(delta: float) -> void:
	if yarn.owner_player and is_instance_valid(yarn.owner_player):
		var dx: float = abs(yarn.global_position.x - yarn.owner_player.global_position.x)
		var p_dy: float = yarn.global_position.y - yarn.owner_player.global_position.y
		if dx <= 24.0 and p_dy >= 14.0 and p_dy <= 36.0:
			if (yarn.owner_player.is_on_ceiling() or yarn.is_on_ceiling()) and yarn.velocity.y < 0.0:
				yarn.velocity.y = 0.0
				yarn.owner_player.velocity.y = 0.0
				yarn.global_position.y = max(yarn.global_position.y, yarn.owner_player.global_position.y + 24.0)
			elif yarn.velocity.y < 0.0:
				yarn.owner_player.velocity.y = yarn.velocity.y
				yarn.owner_player.global_position.y = yarn.global_position.y - 24.0
			elif abs(yarn.dash_hsp) > 100.0:
				yarn.owner_player.apply_knockback(Vector2(yarn.dash_hsp, 0.0))
				yarn.owner_player.global_position.x = yarn.global_position.x
				yarn.owner_player.global_position.y = yarn.global_position.y - 24.0
	
	if yarn.is_on_ceiling() and yarn.velocity.y < 0.0:
		yarn.velocity.y = 0.0
	
	if abs(yarn.dash_hsp) > 100.0:
		yarn.velocity.y = 0.0
		yarn.velocity.x = yarn.dash_hsp
		yarn.dash_hsp = move_toward(yarn.dash_hsp, 0.0, yarn.DASH_FRICTION * delta)
		if yarn.is_on_terrain_wall():
			yarn.dash_hsp = 0.0
	else:
		yarn.dash_hsp = 0.0
		if not yarn.is_on_floor():
			yarn.velocity.y += yarn.gravity * delta
			if yarn.velocity.y > yarn.max_fall_speed:
				yarn.velocity.y = yarn.max_fall_speed
		else:
			if yarn.velocity.y > 0.0:
				yarn.velocity.y = 0.0
		
		var current_friction: float = yarn.friction if yarn.is_on_floor() else (yarn.friction * 0.4)
		yarn.velocity.x = move_toward(yarn.velocity.x, 0.0, current_friction * delta)
	
	if yarn.is_on_floor() and yarn.dash_hsp == 0.0:
		yarn.velocity.x = 0.0
	
	yarn.move_and_slide()
	
	if abs(yarn.dash_hsp) > 100.0:
		var dash_dir: float = sign(yarn.dash_hsp)
		if yarn.owner_player and is_instance_valid(yarn.owner_player):
			var p_dx: float = yarn.owner_player.global_position.x - yarn.global_position.x
			var p_dy_ground: float = abs(yarn.owner_player.global_position.y - yarn.global_position.y)
			if p_dy_ground <= 12.0 and sign(p_dx) == dash_dir and abs(p_dx) <= 36.0:
				yarn.owner_player.apply_knockback(Vector2(yarn.dash_hsp, 0.0))
				yarn.owner_player.global_position.x = yarn.global_position.x + (dash_dir * 26.0)
				yarn.owner_player.global_position.y = yarn.global_position.y
		
		for i in yarn.get_slide_collision_count():
			var col: KinematicCollision2D = yarn.get_slide_collision(i)
			var collider = col.get_collider()
			if collider is YarnBomb and collider != yarn and not collider.is_exploding:
				if abs(col.get_normal().x) > 0.8 and -sign(col.get_normal().x) == dash_dir:
					collider.dash_hsp = yarn.dash_hsp
					collider.velocity.x = yarn.dash_hsp
					collider.velocity.y = 0.0
					collider.global_position.x = yarn.global_position.x + (dash_dir * 26.0)
