extends State
class_name YarnPlacedState

const DASH_GRAVITY_THRESHOLD: float = 112.0
const SAFE_PLAYER_SEPARATION: float = 21.0

var yarn: YarnBomb

func enter(_msg: Dictionary = {}) -> void:
	yarn = actor as YarnBomb
	yarn.update_visual_order()

## Kiểm tra một thực thể có đang bị tường địa hình chặn theo hướng dir hay không.
func _is_blocked_by_terrain_wall(body: CharacterBody2D, dir: float, ignore_body: PhysicsBody2D = null) -> bool:
	if dir == 0.0:
		return false
	if ignore_body:
		body.add_collision_exception_with(ignore_body)
	var col: KinematicCollision2D = body.move_and_collide(Vector2(dir * 2.0, 0.0), true)
	if ignore_body:
		body.remove_collision_exception_with(ignore_body)
	return col != null and abs(col.get_normal().x) > 0.8 and not (col.get_collider() is CharacterBody2D)

## Hủy lực dash ngang của người chơi và chuyển ngay sang Fall nếu đang trên không để rơi đồng bộ với cuộn len.
func _stop_player_dash(p: CharacterBody2D) -> void:
	if p is CatPlayer:
		p.dash_hsp = 0.0
		p.velocity.x = 0.0
		if p.fsm and p.fsm.current_state_name == "launched" and not p.is_on_floor():
			p.fsm.transition_to("fall")

## Kiểm tra người chơi có đang đứng trên đỉnh cuộn len hay không.
func _is_player_on_top() -> bool:
	if not (yarn.owner_player and is_instance_valid(yarn.owner_player)):
		return false
	var dx: float = abs(yarn.global_position.x - yarn.owner_player.global_position.x)
	var p_dy: float = yarn.global_position.y - yarn.owner_player.global_position.y
	return dx <= 19.5 and p_dy >= 10.0 and p_dy <= 24.0

## Xử lý vật lý: kéo theo người chơi trên nóc, trọng lực, ma sát sàn, bay ngang và đẩy thực thể phía trước.
func physics_update(delta: float) -> void:
	var was_player_on_top: bool = _is_player_on_top()
	if was_player_on_top:
		if (yarn.owner_player.is_on_ceiling() or yarn.is_on_ceiling()) and yarn.velocity.y < 0.0:
			yarn.velocity.y = 0.0
			yarn.owner_player.velocity.y = 0.0
			yarn.global_position.y = max(yarn.global_position.y, yarn.owner_player.global_position.y + 18.0)
		elif yarn.velocity.y < 0.0:
			var desired_y: float = yarn.global_position.y - 18.0
			yarn.owner_player.add_collision_exception_with(yarn)
			var up_col: KinematicCollision2D = yarn.owner_player.move_and_collide(Vector2(0.0, desired_y - yarn.owner_player.global_position.y))
			yarn.owner_player.remove_collision_exception_with(yarn)
			if up_col and up_col.get_normal().y > 0.8:
				yarn.velocity.y = 0.0
				yarn.owner_player.velocity.y = 0.0
			else:
				yarn.owner_player.velocity.y = yarn.velocity.y
	
	if yarn.is_on_ceiling() and yarn.velocity.y < 0.0:
		yarn.velocity.y = 0.0
	
	if abs(yarn.dash_hsp) > DASH_GRAVITY_THRESHOLD:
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
	
	if abs(yarn.dash_hsp) > 0.0 and yarn.is_on_terrain_wall():
		var hit_dir: float = sign(yarn.dash_hsp)
		yarn.dash_hsp = 0.0
		yarn.velocity.x = 0.0
		if yarn.owner_player and is_instance_valid(yarn.owner_player):
			if abs(yarn.owner_player.dash_hsp) > 0.0 and sign(yarn.owner_player.dash_hsp) == hit_dir:
				var behind_dx: float = (yarn.global_position.x - yarn.owner_player.global_position.x) * hit_dir
				var dy_abs: float = abs(yarn.global_position.y - yarn.owner_player.global_position.y)
				if behind_dx >= -4.0 and behind_dx <= 36.0 and dy_abs <= 24.0:
					_stop_player_dash(yarn.owner_player)
					if dy_abs <= 12.0 and behind_dx < SAFE_PLAYER_SEPARATION:
						var safe_player_x: float = yarn.global_position.x - (hit_dir * SAFE_PLAYER_SEPARATION)
						yarn.owner_player.add_collision_exception_with(yarn)
						yarn.owner_player.move_and_collide(Vector2(safe_player_x - yarn.owner_player.global_position.x, 0.0))
						yarn.owner_player.remove_collision_exception_with(yarn)
	
	if abs(yarn.dash_hsp) > DASH_GRAVITY_THRESHOLD:
		var dash_dir: float = sign(yarn.dash_hsp)
		if (was_player_on_top or _is_player_on_top()) and yarn.owner_player and is_instance_valid(yarn.owner_player):
			var desired_x: float = yarn.global_position.x
			var desired_y: float = yarn.global_position.y - 18.0
			var blocked_top: bool = _is_blocked_by_terrain_wall(yarn.owner_player, dash_dir, yarn)
			if not blocked_top:
				var move_dx: float = desired_x - yarn.owner_player.global_position.x
				yarn.owner_player.add_collision_exception_with(yarn)
				var top_col: KinematicCollision2D = yarn.owner_player.move_and_collide(Vector2(move_dx, 0.0))
				yarn.owner_player.move_and_collide(Vector2(0.0, desired_y - yarn.owner_player.global_position.y))
				yarn.owner_player.remove_collision_exception_with(yarn)
				if top_col and abs(top_col.get_normal().x) > 0.8 and not (top_col.get_collider() is CharacterBody2D):
					blocked_top = true
				elif _is_blocked_by_terrain_wall(yarn.owner_player, dash_dir, yarn):
					blocked_top = true
			if blocked_top:
				_stop_player_dash(yarn.owner_player)
				yarn.dash_hsp = 0.0
				yarn.velocity.x = 0.0
			else:
				yarn.owner_player.apply_knockback(Vector2(yarn.dash_hsp, 0.0))
		elif yarn.owner_player and is_instance_valid(yarn.owner_player):
			var p_dx: float = yarn.owner_player.global_position.x - yarn.global_position.x
			var p_dy_ground: float = abs(yarn.owner_player.global_position.y - yarn.global_position.y)
			if p_dy_ground <= 8.0 and (p_dx * dash_dir) >= 0.0 and abs(p_dx) <= 24.0:
				var desired_x: float = yarn.global_position.x + (dash_dir * 20.0)
				var desired_y: float = yarn.global_position.y
				var blocked_front: bool = _is_blocked_by_terrain_wall(yarn.owner_player, dash_dir, yarn)
				if not blocked_front:
					var push_dx: float = desired_x - yarn.owner_player.global_position.x
					yarn.owner_player.add_collision_exception_with(yarn)
					var push_col: KinematicCollision2D = null
					if push_dx * dash_dir > 0.0:
						push_col = yarn.owner_player.move_and_collide(Vector2(push_dx, 0.0))
					if push_col and abs(push_col.get_normal().x) > 0.8 and not (push_col.get_collider() is CharacterBody2D):
						yarn.owner_player.remove_collision_exception_with(yarn)
						blocked_front = true
					else:
						yarn.owner_player.move_and_collide(Vector2(0.0, desired_y - yarn.owner_player.global_position.y))
						yarn.owner_player.remove_collision_exception_with(yarn)
						if _is_blocked_by_terrain_wall(yarn.owner_player, dash_dir, yarn):
							blocked_front = true
				if blocked_front:
					_stop_player_dash(yarn.owner_player)
					yarn.dash_hsp = 0.0
					yarn.velocity.x = 0.0
					var cur_sep: float = (yarn.owner_player.global_position.x - yarn.global_position.x) * dash_dir
					if cur_sep < SAFE_PLAYER_SEPARATION:
						var safe_yarn_x: float = yarn.owner_player.global_position.x - (dash_dir * SAFE_PLAYER_SEPARATION)
						yarn.move_and_collide(Vector2(safe_yarn_x - yarn.global_position.x, 0.0))
				else:
					yarn.owner_player.apply_knockback(Vector2(yarn.dash_hsp, 0.0))
		
		if abs(yarn.dash_hsp) > DASH_GRAVITY_THRESHOLD:
			for i in yarn.get_slide_collision_count():
				var col: KinematicCollision2D = yarn.get_slide_collision(i)
				var collider = col.get_collider()
				if collider is YarnBomb and collider != yarn and not collider.is_exploding:
					if abs(col.get_normal().x) > 0.8 and -sign(col.get_normal().x) == dash_dir:
						var desired_x: float = yarn.global_position.x + (dash_dir * 16.0)
						var blocked_yarn: bool = _is_blocked_by_terrain_wall(collider, dash_dir, yarn)
						if not blocked_yarn:
							var move_dx: float = desired_x - collider.global_position.x
							if move_dx * dash_dir > 0.0:
								collider.add_collision_exception_with(yarn)
								var yarn_push_col: KinematicCollision2D = collider.move_and_collide(Vector2(move_dx, 0.0))
								collider.remove_collision_exception_with(yarn)
								if yarn_push_col and abs(yarn_push_col.get_normal().x) > 0.8 and not (yarn_push_col.get_collider() is CharacterBody2D):
									blocked_yarn = true
						if blocked_yarn:
							collider.dash_hsp = 0.0
							collider.velocity.x = 0.0
							yarn.dash_hsp = 0.0
							yarn.velocity.x = 0.0
						else:
							collider.dash_hsp = yarn.dash_hsp
							collider.velocity.x = yarn.dash_hsp
							collider.velocity.y = 0.0
