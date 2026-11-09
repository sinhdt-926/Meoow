extends Node
class_name State

## Tham chiếu đến bộ điều phối FSM và đối tượng sở hữu (CatPlayer, YarnBomb,...).
var fsm: FSM = null
var actor: Node = null

## Gọi một lần khi vừa bước vào trạng thái này.
func enter(_msg: Dictionary = {}) -> void:
	pass

## Gọi một lần khi chuẩn bị rời khỏi trạng thái này.
func exit() -> void:
	pass

## Cập nhật logic từng khung hình (thay thế _process).
func update(_delta: float) -> void:
	pass

## Cập nhật vật lý từng khung hình (thay thế _physics_process).
func physics_update(_delta: float) -> void:
	pass

## Tiếp nhận và xử lý sự kiện phím bấm / chuột.
func handle_input(_event: InputEvent) -> void:
	pass
