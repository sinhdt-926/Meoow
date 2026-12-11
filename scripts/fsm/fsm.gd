extends Node
class_name FSM

signal state_changed(old_state_name: String, new_state_name: String)

@export var initial_state: State

var current_state: State = null
var current_state_name: String = ""
var states: Dictionary = {}
var actor: Node = null

## Tự động quét các node con kế thừa State và kích hoạt trạng thái ban đầu.
func _ready() -> void:
	actor = get_parent()
	
	for child in get_children():
		if child is State:
			register_state(child.name.to_lower(), child)
	
	if not actor.is_node_ready():
		await actor.ready
	
	if initial_state:
		transition_to(initial_state.name.to_lower())

## Đăng ký thủ công hoặc tự động một state vào bộ quản lý FSM.
func register_state(state_name: String, state_node: State) -> void:
	var key: String = state_name.to_lower()
	states[key] = state_node
	state_node.fsm = self
	state_node.actor = actor

## Chuyển đổi trạng thái hiện tại sang trạng thái đích với dữ liệu kèm theo (msg).
func transition_to(target_state_name: String, msg: Dictionary = {}) -> void:
	var key: String = target_state_name.to_lower()
	if not states.has(key):
		push_warning("FSM: Không tìm thấy trạng thái '%s'" % target_state_name)
		return
	
	var new_state: State = states[key]
	if new_state == current_state:
		current_state.enter(msg)
		return
	
	var old_name: String = current_state_name
	if current_state:
		current_state.exit()
	
	current_state = new_state
	current_state_name = key
	current_state.enter(msg)
	
	state_changed.emit(old_name, current_state_name)

## Kiểm tra xem actor hiện có đang bị khóa FSM (intro hoặc chuỗi animation chết/hồi sinh) hay không.
func _is_actor_locked() -> bool:
	if actor == null:
		return false
	if "intro_locked" in actor and actor.intro_locked:
		return true
	if "_is_dying" in actor and actor._is_dying:
		return true
	return false

## Ủy quyền cập nhật vật lý cho trạng thái đang kích hoạt (bỏ qua nếu actor đang HitStop hoặc bị khóa).
func _physics_process(delta: float) -> void:
	if actor and "hit_stop_timer" in actor and actor.hit_stop_timer > 0.0:
		return
	if _is_actor_locked():
		return
	if current_state:
		current_state.physics_update(delta)

## Ủy quyền cập nhật logic cho trạng thái đang kích hoạt.
func _process(delta: float) -> void:
	if actor and "hit_stop_timer" in actor and actor.hit_stop_timer > 0.0:
		return
	if _is_actor_locked():
		return
	if current_state:
		current_state.update(delta)

## Ủy quyền bắt sự kiện input cho trạng thái đang kích hoạt.
func _unhandled_input(event: InputEvent) -> void:
	if _is_actor_locked():
		return
	if current_state:
		current_state.handle_input(event)
