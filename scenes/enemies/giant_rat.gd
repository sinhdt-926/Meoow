extends CharacterBody2D
class_name GiantRat

signal died

@export_group("Movement")
@export var patrol_speed: float = 52.0
@export var charge_speed: float = 240.0
@export var gravity: float = 480.0
@export var max_fall_speed: float = 290.0

@export_group("Patrol Zone")
## Khu vực cố định để chuột đi tuần (kéo thả Area2D có CollisionShape2D hình chữ nhật).
@export var patrol_zone: Area2D = null
## Giá trị dự phòng nếu chưa gán patrol_zone (px tính từ vị trí đặt ban đầu).
@export var patrol_distance_left: float = 140.0
@export var patrol_distance_right: float = 80.0
## Khoảng cách tối đa chuột được phép lao vượt quá mép PatrolZone (khi không có tường) trước khi quay về đi tuần.
@export var max_chase_outside_patrol: float = 196.0
@export var start_facing_right: bool = false
@export var stop_at_ledges: bool = true
@export var idle_duration: float = 0.9

@export_group("Combat & Detection")
## Độ dài tia SightRay nhìn phía trước để phát hiện Player.
@export var sight_range: float = 180.0
## Độ dài tia phát hiện ngắn sau lưng (đặt 0 nếu chỉ muốn dùng tia phía trước).
@export var back_awareness_range: float = 40.0
## Độ cao tối đa phía trên tầm mắt chuột vẫn phát hiện được Player (VD: mèo đứng trên cuộn len ~34px).
## Đặt nhỏ hơn độ cao bệ an toàn (~80px) để mèo đứng trên bệ không bị phát hiện.
@export var sight_height_up: float = 56.0
@export var sight_height_down: float = 16.0
@export var telegraph_duration: float = 0.65
@export var max_charge_duration: float = 2.5
## Thời gian nghỉ chống giật sau khi ngừng đuổi quay về PatrolZone.
@export var leash_cooldown: float = 0.6
@export var stun_duration: float = 2.2
@export var hit_duration: float = 0.4
@export var hit_knockback_speed: float = 110.0
@export var reset_on_player_death: bool = true

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hazard_detector: Area2D = $HazardDetector
@onready var wall_check: RayCast2D = $WallCheck
@onready var edge_check: RayCast2D = $EdgeCheck
@onready var sight_ray: RayCast2D = $SightRay
@onready var fsm: FSM = _find_fsm()

var facing_dir: int = -1
var hit_stop_timer: float = 0.0
var is_dead: bool = false

var _spawn_position: Vector2 = Vector2.ZERO
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _wall_check_dist: float = 24.0
var _edge_check_offset_x: float = 20.0
var _player_ref: CatPlayer = null
var _leash_cooldown_timer: float = 0.0

func _find_fsm() -> FSM:
	for child in get_children():
		if child is FSM:
			return child
	return null

## Khởi tạo nhóm, lớp va chạm, vị trí gốc và kết nối cảm biến bẫy môi trường.
func _ready() -> void:
	add_to_group("blast_receivers")
	add_to_group("enemies")
	
	# Mặc định tắt Layer 4 (0) để mèo chạm chuột lúc thường không chết; chỉ bật Layer 4 (8) khi đang Charge.
	collision_layer = 0
	collision_mask = 1
	floor_stop_on_slope = true
	floor_snap_length = 6.0
	floor_constant_speed = true
	
	_spawn_position = global_position
	if animated_sprite:
		_base_sprite_pos = animated_sprite.position
	if wall_check:
		_wall_check_dist = abs(wall_check.target_position.x)
	if edge_check:
		_edge_check_offset_x = abs(edge_check.position.x)
	
	set_facing(1 if start_facing_right else -1)
	
	if hazard_detector:
		hazard_detector.body_entered.connect(_on_hazard_body_entered)
	
	if reset_on_player_death:
		call_deferred("_connect_player_reset")

func _connect_player_reset() -> void:
	var player: CatPlayer = get_player()
	if player and not player.respawn_reset.is_connected(reset_enemy):
		player.respawn_reset.connect(reset_enemy)

## Tạm dừng vật lý ngắn để tạo cảm giác va chạm/khựng mạnh.
func apply_hit_stop(duration: float = 4.0 / 60.0) -> void:
	hit_stop_timer = duration

## Kích hoạt thời gian nghỉ ngắn chống giật aggro sau khi ngừng truy đuổi (leash).
func start_leash_cooldown() -> void:
	_leash_cooldown_timer = leash_cooldown

func _physics_process(delta: float) -> void:
	if hit_stop_timer > 0.0:
		hit_stop_timer -= delta
	if _leash_cooldown_timer > 0.0:
		_leash_cooldown_timer = max(0.0, _leash_cooldown_timer - delta)

## Đổi hướng nhìn của chuột và lật tương ứng sprite cùng các tia cảm biến tường/mép vực.
func set_facing(dir: int) -> void:
	if dir == 0:
		return
	facing_dir = 1 if dir > 0 else -1
	if animated_sprite:
		animated_sprite.flip_h = (facing_dir < 0)
	if wall_check:
		wall_check.target_position.x = facing_dir * _wall_check_dist
	if edge_check:
		edge_check.position.x = facing_dir * _edge_check_offset_x
	if sight_ray:
		sight_ray.target_position = Vector2(facing_dir * sight_range, 0.0)

## Áp dụng trọng lực chuẩn xuống vận tốc trục Y.
func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = min(velocity.y + gravity * delta, max_fall_speed)
	elif velocity.y > 0.0:
		velocity.y = 0.0

## Lấy hình chữ nhật global (Rect2) từ CollisionShape2D hình chữ nhật bên trong Area2D.
func _get_zone_rect(zone: Area2D) -> Rect2:
	if zone == null or not is_instance_valid(zone):
		return Rect2()
	for child in zone.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var rect_shape: RectangleShape2D = child.shape
			var world_size: Vector2 = rect_shape.size * child.global_scale.abs()
			var top_left: Vector2 = child.global_position - world_size * 0.5
			return Rect2(top_left, world_size)
	return Rect2()

## Trả về ranh giới X [min_x, max_x] của khu vực tuần tra (ưu tiên patrol_zone, dự phòng theo spawn).
func get_patrol_bounds_x() -> Vector2:
	var rect: Rect2 = _get_zone_rect(patrol_zone)
	if rect.size != Vector2.ZERO:
		return Vector2(rect.position.x, rect.end.x)
	return Vector2(_spawn_position.x - patrol_distance_left, _spawn_position.x + patrol_distance_right)

## Trả về tọa độ X trung tâm của khu vực tuần tra để chuột biết hướng quay về.
func get_patrol_center_x() -> float:
	var bounds: Vector2 = get_patrol_bounds_x()
	return (bounds.x + bounds.y) * 0.5

## Kiểm tra chuột hiện đang nằm trong khu vực tuần tra hay đã đi ra ngoài.
func is_in_patrol_zone() -> bool:
	var bounds: Vector2 = get_patrol_bounds_x()
	return global_position.x >= bounds.x and global_position.x <= bounds.y

## Kiểm tra xem chuột đã chạm hoặc vượt quá ranh giới tuần tra theo hướng dir hay chưa.
func is_beyond_patrol_bound(dir: int) -> bool:
	var bounds: Vector2 = get_patrol_bounds_x()
	if dir < 0 and global_position.x <= bounds.x:
		return true
	if dir > 0 and global_position.x >= bounds.y:
		return true
	return false

## Kiểm tra chuột đã lao vượt quá PatrolZone + max_chase_outside_patrol theo hướng dir hay chưa.
func is_too_far_from_patrol(dir: int) -> bool:
	var bounds: Vector2 = get_patrol_bounds_x()
	if dir < 0 and global_position.x <= bounds.x - max_chase_outside_patrol:
		return true
	if dir > 0 and global_position.x >= bounds.y + max_chase_outside_patrol:
		return true
	return false

## Kiểm tra đâm tường địa hình theo hướng di chuyển hiện tại.
func is_hitting_wall(dir: int) -> bool:
	return get_wall_hit_collider(dir) != null

## Trả về collider tường/cơ chế mà chuột vừa chạm theo hướng dir (ưu tiên va chạm slide rồi tới WallCheck).
func get_wall_hit_collider(dir: int) -> Object:
	if is_on_wall():
		for i in get_slide_collision_count():
			var col: KinematicCollision2D = get_slide_collision(i)
			if col.get_normal().x * dir < -0.5:
				return col.get_collider()
	if wall_check:
		wall_check.target_position.x = dir * _wall_check_dist
		wall_check.force_raycast_update()
		if wall_check.is_colliding():
			return wall_check.get_collider()
	return null

## Kiểm tra phía trước có bị hụt sàn (mép vực) hay không.
func is_at_ledge() -> bool:
	if not is_on_floor() or edge_check == null:
		return false
	edge_check.force_raycast_update()
	return not edge_check.is_colliding()

## Tìm và lưu cache tham chiếu CatPlayer trong cây scene hiện tại.
func get_player() -> CatPlayer:
	if _player_ref and is_instance_valid(_player_ref):
		return _player_ref
	var root: Node = get_tree().current_scene
	if root:
		_player_ref = _find_player_recursive(root)
	return _player_ref

func _find_player_recursive(node: Node) -> CatPlayer:
	if node is CatPlayer:
		return node
	for child in node.get_children():
		var found: CatPlayer = _find_player_recursive(child)
		if found:
			return found
	return null

## Dùng trực tiếp SightRay (Layer 1 Địa hình + Layer 2 Player) để phát hiện CatPlayer phía trước (và khoảng ngắn sau lưng).
func can_see_player() -> bool:
	if is_dead or _leash_cooldown_timer > 0.0 or sight_ray == null:
		return false
	
	var player: CatPlayer = get_player()
	if player == null or player.is_dying():
		return false
	
	# 1. Lọc nhanh theo vùng nhìn: phía trước tới sight_range, phía sau tới back_awareness_range,
	#    và chênh lệch độ cao trong khoảng cho phép (mèo đứng trên len vẫn bị thấy, trên bệ cao thì không).
	var eye_pos: Vector2 = sight_ray.global_position
	var target_pos: Vector2 = player.global_position + Vector2(0.0, -4.0)
	var dx: float = target_pos.x - eye_pos.x
	var dy: float = target_pos.y - eye_pos.y
	var in_front: bool = dx * facing_dir >= 0.0
	var max_dist: float = sight_range if in_front else back_awareness_range
	if abs(dx) > max_dist or dy < -sight_height_up or dy > sight_height_down:
		sight_ray.target_position = Vector2(facing_dir * sight_range, 0.0)
		return false
	
	# 2. Bắn SightRay thẳng tới Player: chỉ phát hiện nếu tia chạm Player trước khi chạm tường/thùng.
	sight_ray.target_position = sight_ray.to_local(target_pos)
	sight_ray.force_raycast_update()
	var spotted: bool = sight_ray.is_colliding() and sight_ray.get_collider() is CatPlayer
	sight_ray.target_position = Vector2(facing_dir * sight_range, 0.0)
	return spotted

## Nhận sóng nổ từ YarnBomb: khựng và giật lùi (ngắt Telegraph), nhưng miễn nhiễm khi đang Charge.
func on_blast_hit(blast_origin: Vector2) -> void:
	if is_dead or fsm == null:
		return
	if fsm.current_state_name == "charge" or fsm.current_state_name == "die":
		return
	
	var knock_dir: int = 1 if global_position.x >= blast_origin.x else -1
	apply_hit_stop(4.0 / 60.0)
	fsm.transition_to("hit", {"knock_dir": knock_dir})

## Kích hoạt trạng thái chết (khi chạm nước độc, bẫy điện hoặc môi trường nguy hiểm).
func die() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit()
	if fsm and fsm.states.has("die"):
		fsm.transition_to("die")

func _on_hazard_body_entered(body: Node2D) -> void:
	if body == self or body is GiantRat or body is CatPlayer:
		return
	die()

## Khôi phục lại vị trí và trạng thái ban đầu khi màn chơi/người chơi reset.
func reset_enemy() -> void:
	is_dead = false
	global_position = _spawn_position
	velocity = Vector2.ZERO
	hit_stop_timer = 0.0
	_leash_cooldown_timer = 0.0
	collision_layer = 0
	if animated_sprite:
		animated_sprite.position = _base_sprite_pos
		animated_sprite.modulate = Color.WHITE
	set_facing(1 if start_facing_right else -1)
	if fsm and fsm.states.has("idle"):
		fsm.transition_to("idle")
