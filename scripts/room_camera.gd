extends Camera2D
class_name RoomCamera

enum TransitionMode {
	INSTANT,       ## Chuẩn game gốc Öoo: lật màn hình tức thì khi vượt mép
	SMOOTH_SLIDE   ## Trượt mượt dạng Tween (kiểu Celeste / ElecHead)
}

@export_group("Target & Dimensions")
## Đối tượng camera theo dõi (mặc định tự tìm Player trong scene)
@export var target: Node2D
## Kích thước của 1 khung phòng (384x232 ứng với lưới phòng Stage 1 ở zoom 3x)
@export var room_size: Vector2 = Vector2(384, 232)
## Điểm gốc của hệ toạ độ lưới phòng
@export var grid_origin: Vector2 = Vector2.ZERO

@export_group("Transition")
## Kiểu chuyển camera (Mặc định: INSTANT giống hệt game gốc Öoo)
@export var transition_mode: TransitionMode = TransitionMode.INSTANT
## Thời gian trượt nếu chọn SMOOTH_SLIDE (giây)
@export_range(0.05, 1.0, 0.05) var transition_duration: float = 0.25
@export var transition_trans: Tween.TransitionType = Tween.TRANS_CUBIC
@export var transition_ease: Tween.EaseType = Tween.EASE_OUT

@export_group("Deadzone")
## Khoảng đệm vượt mép (pixel) để tránh rung giật màn hình khi đứng sát biên
@export var border_margin: float = 4.0

var current_room: Vector2i = Vector2i.ZERO
var is_transitioning: bool = false
var _current_tween: Tween = null

signal room_changed(old_room: Vector2i, new_room: Vector2i)
signal transition_finished()

func _ready() -> void:
	# Tự động tìm target nếu chưa gán
	if not target:
		target = get_parent().get_node_or_null("Player")
		if not target:
			target = get_tree().get_first_node_in_group("player")
	
	if target:
		snap_to_target()

func _process(_delta: float) -> void:
	if not target or is_transitioning:
		return
	
	var target_pos: Vector2 = target.global_position
	var desired_room: Vector2i = _get_desired_room(target_pos)
	
	if desired_room != current_room:
		_on_room_boundary_crossed(desired_room)

## Tính toán phòng dựa trên vị trí hiện tại và vùng đệm border_margin
func _get_desired_room(pos: Vector2) -> Vector2i:
	var bounds: Rect2 = get_room_bounds(current_room)
	var new_room: Vector2i = current_room
	
	# Kiểm tra vượt biên ngang với độ trễ border_margin
	if pos.x > bounds.end.x + border_margin:
		new_room.x = int(floor((pos.x - grid_origin.x) / room_size.x))
	elif pos.x < bounds.position.x - border_margin:
		new_room.x = int(floor((pos.x - grid_origin.x) / room_size.x))
	
	# Kiểm tra vượt biên dọc với độ trễ border_margin
	if pos.y > bounds.end.y + border_margin:
		new_room.y = int(floor((pos.y - grid_origin.y) / room_size.y))
	elif pos.y < bounds.position.y - border_margin:
		new_room.y = int(floor((pos.y - grid_origin.y) / room_size.y))
		
	return new_room

func _on_room_boundary_crossed(new_room: Vector2i) -> void:
	var old_room: Vector2i = current_room
	
	# Nếu khoảng cách phòng nhảy vọt (do hồi sinh về checkpoint hoặc teleport)
	# thì luôn snap ngay lập tức, không trượt qua nhiều phòng
	var room_diff: Vector2i = (new_room - current_room).abs()
	if room_diff.x > 1 or room_diff.y > 1:
		snap_to_room(new_room)
		return
	
	current_room = new_room
	room_changed.emit(old_room, new_room)
	
	var target_center: Vector2 = get_room_center(new_room)
	
	if transition_mode == TransitionMode.INSTANT:
		global_position = target_center
	else:
		_slide_to_position(target_center)

func _slide_to_position(target_pos: Vector2) -> void:
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
		
	is_transitioning = true
	_current_tween = create_tween().set_trans(transition_trans).set_ease(transition_ease)
	_current_tween.tween_property(self, "global_position", target_pos, transition_duration)
	_current_tween.finished.connect(func():
		is_transitioning = false
		transition_finished.emit()
	)

## Snap ngay lập tức camera đến phòng chỉ định
func snap_to_room(room_coord: Vector2i) -> void:
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	is_transitioning = false
	var old_room: Vector2i = current_room
	current_room = room_coord
	global_position = get_room_center(room_coord)
	if old_room != room_coord:
		room_changed.emit(old_room, room_coord)

## Snap camera đến phòng chứa target hiện tại (dùng khi khởi động hoặc reset màn chơi)
func snap_to_target() -> void:
	if not target:
		return
	var room_coord: Vector2i = Vector2i(
		int(floor((target.global_position.x - grid_origin.x) / room_size.x)),
		int(floor((target.global_position.y - grid_origin.y) / room_size.y))
	)
	snap_to_room(room_coord)

## Lấy toạ độ tâm của 1 phòng
func get_room_center(room_coord: Vector2i) -> Vector2:
	return Vector2(
		grid_origin.x + room_coord.x * room_size.x + room_size.x / 2.0,
		grid_origin.y + room_coord.y * room_size.y + room_size.y / 2.0
	)

## Lấy hình chữ nhật bao quanh (bounding box) của 1 phòng
func get_room_bounds(room_coord: Vector2i) -> Rect2:
	return Rect2(
		grid_origin.x + room_coord.x * room_size.x,
		grid_origin.y + room_coord.y * room_size.y,
		room_size.x,
		room_size.y
	)
