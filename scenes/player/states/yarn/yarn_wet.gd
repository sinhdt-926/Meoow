extends YarnPlacedState
class_name YarnWetState

## Khi chuyển sang trạng thái ướt: đổi tông màu sẫm nước và kích hoạt cờ dẫn điện.
func enter(msg: Dictionary = {}) -> void:
	super.enter(msg)
	if yarn and yarn.animated_sprite:
		yarn.animated_sprite.modulate = Color(0.5, 0.7, 1.0)

## Khôi phục lại màu sắc khi rời trạng thái ướt.
func exit() -> void:
	if yarn and yarn.animated_sprite:
		yarn.animated_sprite.modulate = Color.WHITE
