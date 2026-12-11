extends CanvasLayer
class_name ScreenCurtain

## Màn che chuyển cảnh gồm 2 mảng đen trượt từ mép trên và mép dưới vào giữa màn hình.
## Tự co giãn theo mọi độ phân giải/tỉ lệ cửa sổ (dùng anchor 0.0..0.5 và 1.0..0.5 + chồng mép 2px ở tâm).

signal curtain_closed
signal curtain_opened

@export var curtain_color: Color = Color(0.0, 0.0, 0.0, 1.0):
	set(value):
		curtain_color = value
		_apply_colors()

@export_group("Default Durations")
@export_range(0.05, 1.5, 0.02) var default_close_duration: float = 0.28
@export_range(0.05, 1.5, 0.02) var default_open_duration: float = 0.28

@onready var root_control: Control = $Root
@onready var top_panel: ColorRect = $Root/TopPanel
@onready var bottom_panel: ColorRect = $Root/BottomPanel

var _progress: float = 0.0 # 0.0 = mở hoàn toàn, 1.0 = đóng kín giữa màn hình
var _tween: Tween = null


func _ready() -> void:
	layer = 100
	add_to_group("screen_curtain")
	_apply_colors()
	set_progress(0.0)


func _apply_colors() -> void:
	if top_panel:
		top_panel.color = curtain_color
	if bottom_panel:
		bottom_panel.color = curtain_color


## Đặt trực tiếp độ đóng màn che (0.0 = mở hẳn, 1.0 = đóng kín).
func set_progress(value: float) -> void:
	_progress = clampf(value, 0.0, 1.0)
	if root_control:
		root_control.visible = (_progress > 0.0005)
	if top_panel:
		top_panel.anchor_left = 0.0
		top_panel.anchor_right = 1.0
		top_panel.anchor_top = 0.0
		top_panel.anchor_bottom = 0.5 * _progress
		top_panel.offset_left = 0.0
		top_panel.offset_right = 0.0
		top_panel.offset_top = 0.0
		top_panel.offset_bottom = 2.0 * _progress
	if bottom_panel:
		bottom_panel.anchor_left = 0.0
		bottom_panel.anchor_right = 1.0
		bottom_panel.anchor_top = 1.0 - 0.5 * _progress
		bottom_panel.anchor_bottom = 1.0
		bottom_panel.offset_left = 0.0
		bottom_panel.offset_right = 0.0
		bottom_panel.offset_top = -2.0 * _progress
		bottom_panel.offset_bottom = 0.0


func get_progress() -> float:
	return _progress


func is_closed() -> bool:
	return _progress >= 0.999


## Pha 2 (Closing): Hai mảng đen trượt từ mép trên và mép dưới vào giữa che kín màn hình.
func close_curtain(duration: float = -1.0) -> void:
	var dur: float = default_close_duration if duration < 0.0 else duration
	_kill_tween()
	if dur <= 0.0:
		set_progress(1.0)
		curtain_closed.emit()
		return
	
	_tween = create_tween()
	_tween.tween_method(set_progress, _progress, 1.0, dur)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _tween.finished
	set_progress(1.0)
	curtain_closed.emit()


## Pha 4 (Opening): Hai mảng đen trượt ngược ra mép trên và mép dưới để lộ màn chơi.
func open_curtain(duration: float = -1.0) -> void:
	var dur: float = default_open_duration if duration < 0.0 else duration
	_kill_tween()
	if dur <= 0.0:
		set_progress(0.0)
		curtain_opened.emit()
		return
	
	_tween = create_tween()
	_tween.tween_method(set_progress, _progress, 0.0, dur)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _tween.finished
	set_progress(0.0)
	curtain_opened.emit()


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
