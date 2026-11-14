extends State
class_name CatLaunchedState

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

## Xử lý quỹ đạo bay: cho phép điều khiển lượn ngang trên không khi bật nảy cao (BombJump), hoặc bay ngang không trọng lực khi Dash mạnh (BombDash).
func physics_update(delta: float) -> void:
	var input_x: float = _get_input_x()
	
	# 1. Đang chịu xung lực phóng ngang cực mạnh (BombDash vượt hố)
	if abs(player.dash_hsp) > player.speed:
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
		
		# Khi đạt đỉnh cú nhảy và bắt đầu rơi xuống hoặc tiếp đất
		if player.velocity.y >= 0.0 and abs(player.dash_hsp) <= (player.speed * 0.5):
			if player.is_on_floor():
				if input_x != 0.0:
					fsm.transition_to("walk")
				else:
					fsm.transition_to("idle")
				return
			else:
				fsm.transition_to("fall")
				return
	
	player.move_and_slide()
	
	# Xử lý va chạm tường & Corner Correction (Ledge Assist) khi Dash ngang:
	# Nếu chân mèo chỉ bị cấn vào mép gạch trên cùng khoảng 1-14 pixel, tự động nâng mèo lên sàn
	if abs(player.dash_hsp) > 0.0 and player.is_on_terrain_wall():
		var dash_dir: float = sign(player.dash_hsp)
		var snapped: bool = false
		for step_up in [3.0, 6.0, 10.0, 14.0]:
			var test_transform: Transform2D = player.global_transform.translated(Vector2(0.0, -step_up))
			if not player.test_move(test_transform, Vector2(dash_dir * 2.0, 0.0)):
				player.global_position.y -= step_up
				snapped = true
				break
		if not snapped:
			player.dash_hsp = 0.0
	
	# Truyền xung lực dash khi húc vào cuộn len phía trước
	for i in player.get_slide_collision_count():
		var col: KinematicCollision2D = player.get_slide_collision(i)
		var collider = col.get_collider()
		if collider is YarnBomb and not collider.is_exploding:
			if abs(col.get_normal().x) > 0.8:
				if abs(player.dash_hsp) > (player.speed * 0.5) and sign(player.dash_hsp) == -sign(col.get_normal().x):
					collider.dash_hsp = player.dash_hsp
					collider.velocity.x = player.dash_hsp
					collider.velocity.y = 0.0
					collider.global_position.x = player.global_position.x + sign(player.dash_hsp) * 26.0
					collider.global_position.y = player.global_position.y

## Lấy hướng nhập từ bàn phím.
func _get_input_x() -> float:
	var x: float = 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	return x
