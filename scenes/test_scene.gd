extends Node2D

@onready var player: CatPlayer = $Player
@onready var camera: RoomCamera = $Camera2D
@onready var status_label: Label = get_node_or_null("UI/Panel/StatusLabel")
@onready var title_label: Label = get_node_or_null("UI/Panel/VBoxContainer/TitleLabel")

func _ready() -> void:
	if player:
		player.yarn_slots_updated.connect(_on_yarn_slots_updated)
	if camera:
		camera.room_changed.connect(_on_room_changed)
	_update_title_label()

func _update_title_label() -> void:
	if not title_label:
		return
	var mode_str = "INSTANT (Chuẩn Öoo)" if (camera and camera.transition_mode == RoomCamera.TransitionMode.INSTANT) else "SMOOTH SLIDE"
	var room_str = "(%d, %d)" % [camera.current_room.x, camera.current_room.y] if camera else "(0, 0)"
	title_label.text = "🐱 MEOOW • CAMERA: %s [Phím T để đổi] • Phòng: %s • [R]: Reset" % [mode_str, room_str]

func _on_room_changed(_old_room: Vector2i, _new_room: Vector2i) -> void:
	_update_title_label()

func _on_yarn_slots_updated(slot_data: Array) -> void:
	if not status_label:
		return
	
	var text_parts: Array[String] = []
	var all_on_cooldown: bool = true
	var placed_count: int = 0
	
	for s in slot_data:
		var slot_num: int = s["slot"]
		var color_tag: String = "[XANH]" if slot_num == 1 else "[CAM]"
		var state = s["state"] # 0: READY, 1: PLACED, 2: COOLDOWN
		
		if state == 0: # READY
			text_parts.append("#%d %s: SẴN SÀNG" % [slot_num, color_tag])
			all_on_cooldown = false
		elif state == 1: # PLACED
			text_parts.append("#%d %s: ĐÃ ĐẶT (TRÊN SÀN)" % [slot_num, color_tag])
			all_on_cooldown = false
			placed_count += 1
		else: # COOLDOWN
			var remain: float = s["cooldown"]
			text_parts.append("#%d %s: HỒI SAU %.1fs" % [slot_num, color_tag, remain])
	
	var hint: String = ""
	if placed_count > 0:
		hint = " • [Chuột Phải]: Kích nổ"
	elif not all_on_cooldown:
		hint = " • [Chuột Trái]: Đặt len (Chỉ trên sàn)"
	
	status_label.text = " • ".join(text_parts) + hint
	
	if all_on_cooldown:
		status_label.modulate = Color(0.9, 0.3, 0.3) # Đỏ cảnh báo đang hồi
	elif placed_count > 0:
		status_label.modulate = Color(1.0, 0.75, 0.25) # Cam vàng
	else:
		status_label.modulate = Color(0.3, 0.9, 0.5) # Xanh lá sẵn sàng

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		# Phím R để reset lại vị trí mèo và dọn dẹp các cuộn len
		if event.keycode == KEY_R:
			if player:
				player.reset_player(Vector2(300, 340))
			if camera:
				camera.snap_to_target()
				_update_title_label()
		# Phím T để chuyển đổi chế độ Camera giữa Instant (Öoo gốc) và Smooth Slide
		elif event.keycode == KEY_T:
			if camera:
				if camera.transition_mode == RoomCamera.TransitionMode.INSTANT:
					camera.transition_mode = RoomCamera.TransitionMode.SMOOTH_SLIDE
				else:
					camera.transition_mode = RoomCamera.TransitionMode.INSTANT
				_update_title_label()
