extends CharacterBody2D
class_name YarnBomb

signal exploded

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var fsm: FSM = _find_fsm()

func _find_fsm() -> FSM:
	for child in get_children():
		if child is FSM:
			return child
	return null

var order_index: int = 1
var is_exploding: bool = false
var owner_player: CharacterBody2D = null
var hit_stop_timer: float = 0.0

@export_group("Physics")
@export var gravity: float = 480.0
@export var max_fall_speed: float = 290.0
@export var friction: float = 1000.0

var dash_hsp: float = 0.0
const DASH_FRICTION: float = 840.0

@export_group("Launch Forces")
@export var launch_up_force: float = 346.0
@export var launch_side_force: float = 480.0

## Khởi tạo nhóm, lớp va chạm và hiển thị ban đầu của quả len.
func _ready() -> void:
	add_to_group("yarn_bombs")
	collision_layer = 4
	collision_mask = 5
	update_visual_order()
	floor_stop_on_slope = true
	floor_snap_length = 6.0
	floor_constant_speed = true

## Tạm dừng xử lý vật lý trong khoảng thời gian nhất định để tạo hiệu ứng dừng hình khi nổ.
func apply_hit_stop(duration: float = 8.0 / 60.0) -> void:
	hit_stop_timer = duration

## Kiểm tra va chạm theo phương ngang với tường địa hình (không tính các thực thể CharacterBody2D).
func is_on_terrain_wall() -> bool:
	for i in get_slide_collision_count():
		var col: KinematicCollision2D = get_slide_collision(i)
		if abs(col.get_normal().x) > 0.8:
			var collider = col.get_collider()
			if not (collider is CharacterBody2D):
				return true
	return false

## Xử lý bộ đếm dừng hình (HitStop); toàn bộ vật lý rơi, trượt và kéo theo người chơi do FSM đảm nhiệm.
func _physics_process(delta: float) -> void:
	if hit_stop_timer > 0.0:
		hit_stop_timer -= delta

## Áp dụng xung lực nhận được từ vụ nổ lên quả len.
func apply_knockback(force: Vector2) -> void:
	velocity = force
	if abs(force.x) > 0.0 and force.y == 0.0:
		dash_hsp = force.x
	else:
		dash_hsp = 0.0

## Gán số thứ tự trong hàng đợi nổ FIFO và cập nhật lại màu sắc hiển thị.
func set_order(new_order: int) -> void:
	order_index = new_order
	update_visual_order()

## Cập nhật hoạt ảnh và màu sắc tương ứng theo số thứ tự của quả len (Len #1: Xanh, Len #2: Cam).
func update_visual_order() -> void:
	if not is_inside_tree() or animated_sprite == null or is_exploding:
		return
	
	animated_sprite.position = Vector2(0.0, -2.5)
	animated_sprite.offset = Vector2.ZERO
	animated_sprite.scale = Vector2(0.552, 0.552)
	if order_index == 1:
		animated_sprite.play("idle")
	else:
		animated_sprite.play("idle_orange")

## Kích nổ quả len (thông qua FSM hoặc thực thi trực tiếp).
func detonate() -> void:
	if is_exploding:
		return
	if fsm and fsm.states.has("exploding"):
		fsm.transition_to("exploding")
	else:
		_execute_detonate()

## Hủy quả len an toàn khi bị thùng hồi phục nghiền đè (trả slot về cooldown để không kẹt slot).
func cancel_by_crush() -> void:
	if is_exploding:
		return
	is_exploding = true
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	exploded.emit()
	queue_free()

## Thực thi toàn bộ chu trình nổ: tắt va chạm, hất mục tiêu 4 hướng, chạy anim nổ và giải phóng node.
func _execute_detonate() -> void:
	is_exploding = true
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	if owner_player and is_instance_valid(owner_player):
		_apply_blast_to_target(owner_player)
	if get_tree():
		var other_yarns: Array = get_tree().get_nodes_in_group("yarn_bombs")
		for other in other_yarns:
			if other != self and is_instance_valid(other) and other is YarnBomb and not other.is_exploding:
				_apply_blast_to_target(other)
		for receiver in get_tree().get_nodes_in_group("blast_receivers"):
			if is_instance_valid(receiver) and receiver.has_method("on_blast_hit"):
				var dx: float = abs(receiver.global_position.x - global_position.x)
				var dy: float = abs(receiver.global_position.y - global_position.y)
				if dx <= 44.0 and dy <= 44.0:
					receiver.on_blast_hit(global_position)
	if animated_sprite:
		animated_sprite.position = Vector2(0, 0)
		animated_sprite.offset = Vector2(0, -39)
		animated_sprite.scale = Vector2(0.552, 0.552)
		animated_sprite.play("explode")
		await animated_sprite.animation_finished
	exploded.emit()
	queue_free()

## Kiểm tra xem có người chơi hoặc quả len nào khác đang đứng đè lên đỉnh của thực thể mục tiêu hay không.
func _has_entity_on_top(target: CharacterBody2D) -> bool:
	if target != owner_player and owner_player and is_instance_valid(owner_player):
		var p_dx: float = abs(owner_player.global_position.x - target.global_position.x)
		if p_dx <= 19.5 and owner_player.global_position.y < target.global_position.y:
			var p_dy: float = target.global_position.y - owner_player.global_position.y
			if p_dy >= 10.0 and p_dy <= 26.0:
				return true
	
	for other in get_tree().get_nodes_in_group("yarn_bombs"):
		if other != target and other != self and is_instance_valid(other) and other is YarnBomb and not other.is_exploding:
			var y_dx: float = abs(other.global_position.x - target.global_position.x)
			if y_dx <= 15.5 and other.global_position.y < target.global_position.y:
				var y_dy: float = target.global_position.y - other.global_position.y
				if y_dy >= 8.0 and y_dy <= 24.0:
					return true
	return false

## Tính toán và áp dụng xung lực hất theo 4 hướng AABB cố định (Trên, Dưới, Trái, Phải) lên mục tiêu.
func _apply_blast_to_target(target: CharacterBody2D) -> void:
	var dx: float = target.global_position.x - global_position.x
	var dy: float = target.global_position.y - global_position.y
	
	var dist_x: float = abs(dx)
	var dist_y: float = abs(dy)
	
	# Bỏ qua nếu mục tiêu nằm quá xa tâm nổ ở cả 2 trục
	if dist_x > 40.0 or dist_y > 40.0:
		return
	
	# Phân loại theo trục ưu thế (Dominant Axis) để tránh trường hợp rơi cạnh nhau bị nổ nhầm thành nổ cắm xuống
	if dist_x >= dist_y:
		# TRỤC NGANG ƯU THẾ (Bên Trái hoặc Bên Phải):
		if dist_x >= 6.0 and dist_x <= 40.0 and dist_y <= 24.0:
			var side_dir: float = sign(dx)
			target.apply_knockback(Vector2(side_dir * launch_side_force, 0.0))
			if target.has_method("apply_hit_stop"):
				target.apply_hit_stop(8.0 / 60.0)
			return
	else:
		# TRỤC DỌC ƯU THẾ (Phía Trên hoặc Phía Dưới):
		if dist_y >= 6.0 and dist_y <= 40.0 and dist_x <= 24.0:
			if dy < 0.0:
				# HỘP TRÊN (TOP ZONE):
				var has_stacked: bool = _has_entity_on_top(target)
				var v_force: float = launch_up_force * (2.3 / 4.2) if has_stacked else launch_up_force
				target.apply_knockback(Vector2(0.0, -v_force))
				if target.has_method("apply_hit_stop"):
					target.apply_hit_stop(8.0 / 60.0)
				return
			else:
				# HỘP DƯỚI (BOTTOM ZONE):
				target.apply_knockback(Vector2(0.0, launch_up_force))
				if target.has_method("apply_hit_stop"):
					target.apply_hit_stop(8.0 / 60.0)
				return
