extends State
class_name CatLaunchedState

const SAFE_YARN_SEPARATION: float = 21.0

var player: CatPlayer

func enter(msg: Dictionary = {}) -> void:
	player = actor as CatPlayer
	if player and player.animated_sprite:
		player.animated_sprite.play("idle")
	if msg.has("force"):
		var force: Vector2 = msg["force"]
		player.velocity = force
		if abs(force.x) > 0.0 and force.y == 0.0:
			player.dash_hsp = force.x
		else:
			player.dash_hsp = 0.0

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

## Xử lý quỹ đạo bay: cho phép điều khiển lượn ngang trên không khi bật nảy cao (BombJump), hoặc bay ngang không trọng lực khi Dash mạnh (BombDash).
func physics_update(delta: float) -> void:
	var input_x: float = _get_input_x()
	var is_dashing: bool = abs(player.dash_hsp) > player.speed
	
	# 1. Đang chịu xung lực phóng ngang cực mạnh (BombDash vượt hố)
	if is_dashing:
		player.velocity.y = 0.0
		player.velocity.x = player.dash_hsp
		player.dash_hsp = move_toward(player.dash_hsp, 0.0, player.DASH_FRICTION * delta)
		if input_x != 0.0:
			player.animated_sprite.flip_h = (input_x < 0.0)
	else:
		# 2. Xung lực nhảy thẳng đứng (BombJump) hoặc Dash ngang đã giảm tốc:
		# Cho phép người chơi điều khiển lượn trái/phải trên không để đáp lên bục
		player.dash_hsp = move_toward(player.dash_hsp, 0.0, player.DASH_FRICTION * delta)
		
		var move_hsp: float = input_x * player.speed
		if abs(player.dash_hsp) > 0.0:
			player.velocity.x = clamp(move_hsp + player.dash_hsp, -player.speed, player.speed)
		else:
			player.velocity.x = move_hsp
		
		if input_x != 0.0:
			player.animated_sprite.flip_h = (input_x < 0.0)
		
		player.velocity.y += player.gravity * delta
		if player.velocity.y > player.max_fall_speed:
			player.velocity.y = player.max_fall_speed
	
	player.move_and_slide()
	
	# Khi đạt đỉnh cú nhảy và bắt đầu rơi xuống hoặc tiếp đất
	if not is_dashing and player.velocity.y >= 0.0 and abs(player.dash_hsp) <= (player.speed * 0.5):
		if player.is_on_floor():
			if input_x != 0.0:
				fsm.transition_to("walk")
			else:
				fsm.transition_to("idle")
			return
		else:
			fsm.transition_to("fall")
			return
	
	# Xử lý va chạm tường & Corner Correction (Ledge Assist) khi Dash ngang:
	# Nếu chân mèo chỉ bị cấn vào mép gạch trên cùng khoảng 1-6 pixel, tự động nâng mèo lên sàn
	if abs(player.dash_hsp) > 0.0 and player.is_on_terrain_wall():
		var dash_dir: float = sign(player.dash_hsp)
		var snapped: bool = false
		for step_up in [2.0, 4.0, 6.0]:
			if not player.test_move(player.global_transform, Vector2(0.0, -step_up)):
				var test_transform: Transform2D = player.global_transform.translated(Vector2(0.0, -step_up))
				if not player.test_move(test_transform, Vector2(dash_dir * 2.0, 0.0)):
					player.global_position.y -= step_up
					snapped = true
					break
		if not snapped:
			player.dash_hsp = 0.0
			player.velocity.x = 0.0
			for y in player.get_tree().get_nodes_in_group("yarn_bombs"):
				if is_instance_valid(y) and y is YarnBomb and not y.is_exploding:
					if abs(y.dash_hsp) > 0.0 and sign(y.dash_hsp) == dash_dir:
						var behind_dx: float = (player.global_position.x - y.global_position.x) * dash_dir
						var dy_abs: float = abs(player.global_position.y - y.global_position.y)
						if behind_dx >= -4.0 and behind_dx <= 36.0 and dy_abs <= 24.0:
							y.dash_hsp = 0.0
							y.velocity.x = 0.0
							if dy_abs <= 12.0 and behind_dx < SAFE_YARN_SEPARATION:
								var safe_yarn_x: float = player.global_position.x - (dash_dir * SAFE_YARN_SEPARATION)
								y.move_and_collide(Vector2(safe_yarn_x - y.global_position.x, 0.0))
			if not player.is_on_floor():
				fsm.transition_to("fall")
				return
	
	# Truyền xung lực dash khi húc vào cuộn len phía trước
	for i in player.get_slide_collision_count():
		var col: KinematicCollision2D = player.get_slide_collision(i)
		var collider = col.get_collider()
		if collider is YarnBomb and not collider.is_exploding:
			if abs(col.get_normal().x) > 0.8:
				if abs(player.dash_hsp) > (player.speed * 0.5) and sign(player.dash_hsp) == -sign(col.get_normal().x):
					var push_dir: float = sign(player.dash_hsp)
					var desired_x: float = player.global_position.x + push_dir * 20.0
					var desired_y: float = player.global_position.y
					var blocked_yarn: bool = _is_blocked_by_terrain_wall(collider, push_dir, player)
					if not blocked_yarn:
						var push_dx: float = desired_x - collider.global_position.x
						collider.add_collision_exception_with(player)
						var push_col: KinematicCollision2D = null
						if push_dx * push_dir > 0.0:
							push_col = collider.move_and_collide(Vector2(push_dx, 0.0))
						if push_col and abs(push_col.get_normal().x) > 0.8 and not (push_col.get_collider() is CharacterBody2D):
							collider.remove_collision_exception_with(player)
							blocked_yarn = true
						else:
							collider.move_and_collide(Vector2(0.0, desired_y - collider.global_position.y))
							collider.remove_collision_exception_with(player)
							if _is_blocked_by_terrain_wall(collider, push_dir, player):
								blocked_yarn = true
					if blocked_yarn:
						collider.dash_hsp = 0.0
						collider.velocity.x = 0.0
						player.dash_hsp = 0.0
						player.velocity.x = 0.0
						var cur_sep: float = (collider.global_position.x - player.global_position.x) * push_dir
						if cur_sep < SAFE_YARN_SEPARATION:
							var safe_player_x: float = collider.global_position.x - (push_dir * SAFE_YARN_SEPARATION)
							player.add_collision_exception_with(collider)
							player.move_and_collide(Vector2(safe_player_x - player.global_position.x, 0.0))
							player.remove_collision_exception_with(collider)
						if not player.is_on_floor():
							fsm.transition_to("fall")
							return
					else:
						collider.dash_hsp = player.dash_hsp
						collider.velocity.x = player.dash_hsp
						collider.velocity.y = 0.0

## Lấy hướng nhập từ bàn phím.
func _get_input_x() -> float:
	var x: float = 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	return x
