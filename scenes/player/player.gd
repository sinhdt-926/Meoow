extends CharacterBody2D
class_name CatPlayer

@export_group("Movement")
@export var speed: float = 112.0

@export_group("Gravity & Fall")
@export var gravity: float = 480.0
@export var max_fall_speed: float = 290.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox")
@onready var fsm: FSM = _find_fsm()

func _find_fsm() -> FSM:
	for child in get_children():
		if child is FSM:
			return child
	return null

var yarn_scene: PackedScene = preload("res://scenes/player/yarn.tscn")

const MAX_YARNS: int = 2
const YARN_COOLDOWN_TIME: float = 0.8

## Số slot cuộn len hiện có (bắt đầu với 1 slot; nhặt cuộn len thứ 2 sẽ mở khóa vĩnh viễn thành 2 slot).
@export_range(1, 2, 1) var unlocked_yarns: int = 1

enum SlotState { READY, PLACED, COOLDOWN }
var slot_states: Array[SlotState] = [SlotState.READY, SlotState.READY]
var slot_cooldowns: Array[float] = [0.0, 0.0]
var slot_yarns: Array[YarnBomb] = [null, null]

var active_yarn_queue: Array[YarnBomb] = []

var dash_hsp: float = 0.0
const DASH_FRICTION: float = 840.0
var hit_stop_timer: float = 0.0
var _spawn_position: Vector2 = Vector2.ZERO
var _is_dying: bool = false

## Khóa toàn bộ xử lý điều khiển/FSM trong lúc chạy đoạn animation mở đầu.
var intro_locked: bool = false
## Mở khóa từng phím điều khiển (dùng cho tutorial tuần tự A -> D -> Chuột trái -> Chuột phải).
var can_move_left: bool = true
var can_move_right: bool = true
var can_place_yarn_input: bool = true
var can_detonate_yarn_input: bool = true

signal yarn_status_changed(can_place: bool)
signal yarn_count_changed(current_count: int, max_count: int)
signal yarn_slots_updated(slot_data: Array)
signal second_yarn_unlocked
signal yarn_placed(yarn: YarnBomb)
signal yarn_detonated
signal died

## Thiết lập va chạm sàn và phát trạng thái slot ban đầu.
func _ready() -> void:
	collision_layer = 2
	collision_mask = 5
	floor_stop_on_slope = true
	floor_snap_length = 6.0
	floor_constant_speed = true
	_spawn_position = global_position
	if hurtbox:
		hurtbox.body_entered.connect(_on_hurtbox_body_entered)
	_emit_yarn_status()

func _on_hurtbox_body_entered(_body: Node2D) -> void:
	die()

## Cập nhật điểm hồi sinh mới khi người chơi đi qua Checkpoint.
func set_spawn_position(pos: Vector2) -> void:
	_spawn_position = pos

## Mở khóa vĩnh viễn slot cuộn len thứ 2 (giữ nguyên qua các lần chết/hồi sinh).
func unlock_second_yarn() -> void:
	if unlocked_yarns >= MAX_YARNS:
		return
	unlocked_yarns = MAX_YARNS
	slot_states[1] = SlotState.READY
	slot_cooldowns[1] = 0.0
	slot_yarns[1] = null
	second_yarn_unlocked.emit()
	_emit_yarn_status()

## Kích hoạt cái chết của nhân vật (chạm gai, chuột húc hoặc bị thùng hồi phục nghiền) và reset phòng.
func die() -> void:
	if _is_dying:
		return
	_is_dying = true
	died.emit()
	call_deferred("reset_player", _spawn_position)

## Tạm dừng xử lý vật lý trong một khoảng thời gian ngắn để tạo hiệu ứng dừng hình khi va chạm/nổ.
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

## Xử lý bộ đếm dừng hình (HitStop) và hồi chiêu các slot len; logic di chuyển do FSM đảm nhiệm.
func _physics_process(delta: float) -> void:
	if hit_stop_timer > 0.0:
		hit_stop_timer -= delta
		return
	
	var cooldown_updated: bool = false
	for i in range(unlocked_yarns):
		if slot_states[i] == SlotState.COOLDOWN:
			slot_cooldowns[i] -= delta
			cooldown_updated = true
			if slot_cooldowns[i] <= 0.0:
				slot_cooldowns[i] = 0.0
				slot_states[i] = SlotState.READY
				cooldown_updated = true
	
	if cooldown_updated:
		_emit_yarn_status()

## Bật hoặc tắt nhanh toàn bộ 4 phím điều khiển của nhân vật.
func set_all_controls_enabled(enabled: bool) -> void:
	can_move_left = enabled
	can_move_right = enabled
	can_place_yarn_input = enabled
	can_detonate_yarn_input = enabled

## Trả về hướng di chuyển ngang theo 2 phím A / D (tôn trọng khóa intro và khóa từng phím).
func get_move_input_x() -> float:
	if intro_locked:
		return 0.0
	var x: float = 0.0
	if can_move_left and Input.is_action_pressed("move_left"):
		x -= 1.0
	if can_move_right and Input.is_action_pressed("move_right"):
		x += 1.0
	return x

## Bắt sự kiện chuột để kích hoạt đặt len (Chuột trái) hoặc kích nổ (Chuột phải).
func _input(event: InputEvent) -> void:
	if intro_locked:
		return
	
	if can_place_yarn_input and event.is_action_pressed("place_yarn"):
		place_yarn()
		return
	
	if can_detonate_yarn_input and event.is_action_pressed("detonate_yarn"):
		detonate_yarn()

## Kiểm tra xem nhân vật có đủ điều kiện đứng trên sàn hoặc đứng trên đỉnh một cuộn len khác để đặt len hay không.
func can_place_yarn() -> bool:
	if is_on_floor():
		return true
	
	for yarn in get_tree().get_nodes_in_group("yarn_bombs"):
		if is_instance_valid(yarn) and not yarn.is_exploding:
			var diff: Vector2 = global_position - yarn.global_position
			if diff.y >= -24.0 and diff.y <= -10.0 and abs(diff.x) <= 19.5:
				return true
	return false

## Khởi tạo quả len mới dưới chân, nâng nhân vật lên 1 ô và đưa quả len vào hàng đợi FIFO.
func place_yarn() -> void:
	if not can_place_yarn():
		return
	
	var target_slot: int = -1
	for i in range(unlocked_yarns):
		if slot_states[i] == SlotState.READY:
			target_slot = i
			break
	
	if target_slot == -1:
		return
	
	var space_state = get_world_2d().direct_space_state
	var ceiling_query = PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0.0, -26.0))
	var exclude_list: Array[RID] = [get_rid()]
	for y in get_tree().get_nodes_in_group("yarn_bombs"):
		if is_instance_valid(y):
			exclude_list.append(y.get_rid())
	ceiling_query.exclude = exclude_list
	var ceiling_hit = space_state.intersect_ray(ceiling_query)
	if not ceiling_hit.is_empty():
		return
	
	var surface_y: float = global_position.y + 10.0
	for y in get_tree().get_nodes_in_group("yarn_bombs"):
		if is_instance_valid(y) and not y.is_exploding:
			var diff: Vector2 = global_position - y.global_position
			if diff.y >= -24.0 and diff.y <= -10.0 and abs(diff.x) <= 19.5:
				surface_y = y.global_position.y - 8.0
				break
	
	var spawn_pos: Vector2 = Vector2(global_position.x, surface_y - 8.0)
	var yarn: YarnBomb = yarn_scene.instantiate()
	yarn.global_position = spawn_pos
	yarn.owner_player = self
	get_parent().add_child(yarn)
	
	yarn.velocity = Vector2.ZERO
	yarn.dash_hsp = 0.0
	global_position.y = spawn_pos.y - 18.0
	velocity = Vector2.ZERO
	dash_hsp = 0.0
	
	slot_states[target_slot] = SlotState.PLACED
	slot_yarns[target_slot] = yarn
	active_yarn_queue.append(yarn)
	_update_yarn_badges()
	
	yarn.exploded.connect(_on_yarn_exploded.bind(yarn))
	yarn_placed.emit(yarn)
	_emit_yarn_status()

## Kích nổ quả len được đặt sớm nhất theo quy tắc FIFO và chuyển slot tương ứng sang trạng thái hồi chiêu.
func detonate_yarn() -> void:
	if active_yarn_queue.is_empty():
		return
	
	var yarn_to_detonate: YarnBomb = active_yarn_queue[0]
	if not is_instance_valid(yarn_to_detonate):
		active_yarn_queue.remove_at(0)
		return
	
	for i in range(MAX_YARNS):
		if slot_yarns[i] == yarn_to_detonate:
			slot_states[i] = SlotState.COOLDOWN
			slot_cooldowns[i] = YARN_COOLDOWN_TIME
			slot_yarns[i] = null
			break
	
	active_yarn_queue.remove_at(0)
	_update_yarn_badges()
	_emit_yarn_status()
	
	yarn_to_detonate.detonate()
	yarn_detonated.emit()

## Xử lý dọn dẹp hàng đợi và slot khi một quả len kết thúc vụ nổ.
func _on_yarn_exploded(yarn: YarnBomb) -> void:
	if yarn in active_yarn_queue:
		active_yarn_queue.erase(yarn)
		_update_yarn_badges()
	
	for i in range(MAX_YARNS):
		if slot_yarns[i] == yarn:
			slot_states[i] = SlotState.COOLDOWN
			slot_cooldowns[i] = YARN_COOLDOWN_TIME
			slot_yarns[i] = null
			_emit_yarn_status()
			break

## Cập nhật lại số thứ tự hiển thị của các quả len đang có trên bản đồ theo thứ tự hàng đợi.
func _update_yarn_badges() -> void:
	for idx in range(active_yarn_queue.size()):
		var y = active_yarn_queue[idx]
		if is_instance_valid(y):
			y.set_order(idx + 1)

## Áp dụng xung lực nổ và chuyển FSM sang trạng thái Launched (kể cả khi đang bay trên không).
func apply_knockback(force: Vector2) -> void:
	velocity = force
	if abs(force.x) > 0.0 and force.y == 0.0:
		dash_hsp = force.x
	else:
		dash_hsp = 0.0
	
	if fsm and fsm.states.has("launched"):
		fsm.transition_to("launched", {"force": force})

## Đặt lại trạng thái nhân vật về vị trí chỉ định, xóa toàn bộ len, phục hồi các thùng phá hủy và đưa FSM về Idle.
func reset_player(target_pos: Vector2) -> void:
	_is_dying = false
	global_position = target_pos
	velocity = Vector2.ZERO
	dash_hsp = 0.0
	hit_stop_timer = 0.0
	
	active_yarn_queue.clear()
	for i in range(MAX_YARNS):
		if is_instance_valid(slot_yarns[i]):
			slot_yarns[i].queue_free()
		slot_yarns[i] = null
		slot_states[i] = SlotState.READY
		slot_cooldowns[i] = 0.0
	
	var extra_yarns: Array = get_tree().get_nodes_in_group("yarn_bombs")
	for y in extra_yarns:
		if is_instance_valid(y):
			y.queue_free()
	
	get_tree().call_group("resettable_crates", "reset_crate")
	get_tree().call_group("resettable_mechanisms", "reset_mechanism")
	
	if fsm:
		fsm.transition_to("idle")
	
	_emit_yarn_status()

## Phát các tín hiệu cập nhật trạng thái slot, số lượng len và khả năng đặt len cho giao diện người dùng.
func _emit_yarn_status() -> void:
	var placed_count: int = active_yarn_queue.size()
	var ready_count: int = 0
	var slot_info: Array = []
	
	for i in range(unlocked_yarns):
		slot_info.append({
			"slot": i + 1,
			"state": slot_states[i],
			"cooldown": slot_cooldowns[i]
		})
		if slot_states[i] == SlotState.READY:
			ready_count += 1
	
	yarn_count_changed.emit(placed_count, unlocked_yarns)
	yarn_status_changed.emit(ready_count > 0 and can_place_yarn())
	yarn_slots_updated.emit(slot_info)
