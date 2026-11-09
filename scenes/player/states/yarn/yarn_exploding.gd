extends State
class_name YarnExplodingState

var yarn: YarnBomb

## Khi vào trạng thái Exploding: ủy quyền thực thi chu trình nổ cho Yarn.
func enter(_msg: Dictionary = {}) -> void:
	yarn = actor as YarnBomb
	if yarn:
		yarn._execute_detonate()
