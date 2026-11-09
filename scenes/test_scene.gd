extends Node2D

@onready var player: CatPlayer = $Player
@onready var status_label: Label = $UI/Panel/StatusLabel

func _ready() -> void:
	if player:
		player.yarn_slots_updated.connect(_on_yarn_slots_updated)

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
	# Phím R để reset lại vị trí mèo và dọn dẹp các cuộn len
	if event is InputEventKey and event.is_pressed() and event.keycode == KEY_R:
		if player:
			player.reset_player(Vector2(300, 340))
