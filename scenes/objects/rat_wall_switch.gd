@tool
extends StaticBody2D
class_name RatWallSwitch

## Nút công tắc chịu lực gắn tường (mặc định gắn tường trái, mặt hứng hướng sang phải).
## Chỉ kích hoạt khi GiantRat lao húc (Charge) đâm thẳng vào; bom len nổ trúng chỉ tạo rung lắc từ chối.

signal activated
signal rejected_blast
signal released

const FLASH_SHADER_CODE: String = """
shader_type canvas_item;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash_amount);
}
"""

@export_group("Mount & Connection")
## Hướng mặt nút nhô ra: +1 = gắn tường trái (nhô sang phải), -1 = gắn tường phải (nhô sang trái).
@export_enum("Mount Left Wall (Face Right):1", "Mount Right Wall (Face Left):-1") var facing_dir: int = 1:
	set(value):
		facing_dir = 1 if value >= 0 else -1
		_apply_visual_layout()
		queue_redraw()

## Danh sách các Cửa sập (SideShutterGate) được điều khiển bởi nút này.
@export var target_gates: Array[SideShutterGate] = []:
	set(value):
		target_gates = value
		if wire_drawer:
			wire_drawer.queue_redraw()

## Vẽ dây dẫn tín hiệu công nghiệp nối từ nút tới cửa sập (sáng lên khi kích hoạt).
@export var show_connection_wire: bool = true:
	set(value):
		show_connection_wire = value
		if wire_drawer:
			wire_drawer.visible = show_connection_wire
			wire_drawer.queue_redraw()

@export_group("Behavior")
## Nếu >= 0 sẽ ghi đè thời gian mở của cửa sập; để -1 để dùng open_duration mặc định của từng cửa.
@export var override_open_duration: float = -1.0
## Tự reset trạng thái nút khi người chơi chết/reset phòng.
@export var reset_on_player_death: bool = true

@export_group("VFX")
@export var smoke_texture: Texture2D = preload("res://assets/Sewers/32x32/animations/fx/smoke.png")

@onready var bumper_sprite: Sprite2D = get_node_or_null("BumperSprite")
@onready var housing_sprite: Sprite2D = get_node_or_null("HousingSprite")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var impact_detector: Area2D = get_node_or_null("ImpactDetector")
@onready var impact_shape: CollisionShape2D = get_node_or_null("ImpactDetector/CollisionShape2D")
@onready var wire_drawer: Node2D = get_node_or_null("WireDrawer")

var is_pressed: bool = false
var _press_depth: float = 0.0 # 0.0 = nhô ra ngoài, 1.0 = lún sâu vào trong
var _reject_shake_offset: float = 0.0
var _retrigger_guard_timer: float = 0.0
var _remaining_ratio: float = 0.0
var _in_warning: bool = false
var _anim_tween: Tween = null
var _flash_material: ShaderMaterial = null


func _ready() -> void:
	_apply_visual_layout()
	if wire_drawer:
		wire_drawer.visible = show_connection_wire
		if not wire_drawer.draw.is_connected(_draw_connection_wires):
			wire_drawer.draw.connect(_draw_connection_wires)
		wire_drawer.queue_redraw()
	
	if Engine.is_editor_hint():
		set_physics_process(false)
		queue_redraw()
		return
	
	add_to_group("blast_receivers")
	add_to_group("resettable_mechanisms")
	collision_layer = 1
	collision_mask = 0
	_setup_flash_material()
	
	if impact_detector:
		impact_detector.collision_layer = 0
		impact_detector.collision_mask = 8 # Layer 4: GiantRat chỉ bật layer 8 khi đang Charge
		if not impact_detector.body_entered.is_connected(_on_impact_body_entered):
			impact_detector.body_entered.connect(_on_impact_body_entered)
	
	_connect_gate_signals()
	if reset_on_player_death:
		call_deferred("_connect_player_reset")
	
	set_physics_process(true)
	queue_redraw()


func _setup_flash_material() -> void:
	if not bumper_sprite:
		return
	var shader := Shader.new()
	shader.code = FLASH_SHADER_CODE
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = shader
	_flash_material.set_shader_parameter("flash_amount", 0.0)
	bumper_sprite.material = _flash_material


func _set_flash(amount: float) -> void:
	if _flash_material:
		_flash_material.set_shader_parameter("flash_amount", clampf(amount, 0.0, 1.0))


func _connect_gate_signals() -> void:
	for gate in target_gates:
		if gate and is_instance_valid(gate):
			if not gate.closed.is_connected(_on_target_gate_closed):
				gate.closed.connect(_on_target_gate_closed)
			if not gate.countdown_updated.is_connected(_on_target_gate_countdown):
				gate.countdown_updated.connect(_on_target_gate_countdown)


func _connect_player_reset() -> void:
	var root: Node = get_tree().current_scene
	if not root:
		return
	var player: CatPlayer = _find_player_recursive(root)
	if player and not player.respawn_reset.is_connected(_on_player_respawn_reset):
		player.respawn_reset.connect(_on_player_respawn_reset)


func _on_player_respawn_reset() -> void:
	reset_mechanism()


func _find_player_recursive(node: Node) -> CatPlayer:
	if node is CatPlayer:
		return node
	for child in node.get_children():
		var found: CatPlayer = _find_player_recursive(child)
		if found:
			return found
	return null


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	
	if _retrigger_guard_timer > 0.0:
		_retrigger_guard_timer = maxf(0.0, _retrigger_guard_timer - delta)
	
	if is_pressed and _in_warning:
		queue_redraw()
		if wire_drawer:
			wire_drawer.queue_redraw()


## Được gọi trực tiếp từ RatChargeState khi GiantRat húc trúng hoặc từ ImpactDetector Area2D.
func on_rat_charge_hit(rat: GiantRat, charge_dir: int) -> void:
	if Engine.is_editor_hint():
		return
	# Chỉ nhận cú húc hướng thẳng vào mặt nút (tường trái facing_dir = 1 -> chuột húc trái charge_dir = -1)
	if charge_dir != -facing_dir:
		return
	if _retrigger_guard_timer > 0.0:
		return
	
	_retrigger_guard_timer = 0.25
	is_pressed = true
	_in_warning = false
	_remaining_ratio = 1.0
	
	_kill_tween()
	_anim_tween = create_tween()
	_anim_tween.set_parallel(true)
	_anim_tween.tween_method(_set_press_depth, _press_depth, 1.0, 0.07)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_method(_set_flash, 1.0, 0.0, 0.22)
	
	_spawn_impact_burst(true)
	
	for gate in target_gates:
		if gate and is_instance_valid(gate):
			gate.open_gate(override_open_duration)
	
	activated.emit()
	queue_redraw()
	if wire_drawer:
		wire_drawer.queue_redraw()


func _on_impact_body_entered(body: Node2D) -> void:
	if not (body is GiantRat):
		return
	var rat: GiantRat = body as GiantRat
	if rat.is_dead or rat.fsm == null:
		return
	if rat.fsm.current_state_name != "charge":
		return
	on_rat_charge_hit(rat, rat.facing_dir)


## Sóng nổ từ YarnBomb KHÔNG đủ lực mở nút: chỉ rung lắc từ chối để báo hiệu cho người chơi.
func on_blast_hit(_blast_origin: Vector2) -> void:
	if Engine.is_editor_hint() or is_pressed:
		return
	
	_kill_tween()
	_anim_tween = create_tween()
	_anim_tween.tween_method(_set_reject_offset, 0.0, -2.5 * facing_dir, 0.04)
	_anim_tween.tween_method(_set_reject_offset, -2.5 * facing_dir, 1.5 * facing_dir, 0.05)
	_anim_tween.tween_method(_set_reject_offset, 1.5 * facing_dir, -1.0 * facing_dir, 0.04)
	_anim_tween.tween_method(_set_reject_offset, -1.0 * facing_dir, 0.0, 0.05)
	_set_flash(0.45)
	_anim_tween.parallel().tween_method(_set_flash, 0.45, 0.0, 0.16)
	
	_spawn_impact_burst(false)
	rejected_blast.emit()


func _on_target_gate_countdown(remaining: float, total: float) -> void:
	if not is_pressed:
		return
	_remaining_ratio = clampf(remaining / maxf(0.01, total), 0.0, 1.0)
	_in_warning = remaining <= 0.85
	queue_redraw()
	if wire_drawer:
		wire_drawer.queue_redraw()


func _on_target_gate_closed() -> void:
	# Chỉ nhả nút khi TẤT CẢ các cửa liên kết đã đóng
	for gate in target_gates:
		if gate and is_instance_valid(gate) and gate.is_open:
			return
	_release_switch(false)


func _release_switch(instant: bool) -> void:
	var was_pressed: bool = is_pressed
	is_pressed = false
	_in_warning = false
	_remaining_ratio = 0.0
	_reject_shake_offset = 0.0
	_kill_tween()
	
	if instant:
		_set_press_depth(0.0)
		_set_flash(0.0)
	else:
		_anim_tween = create_tween()
		_anim_tween.tween_method(_set_press_depth, _press_depth, 0.0, 0.16)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	if was_pressed:
		released.emit()
	queue_redraw()
	if wire_drawer:
		wire_drawer.queue_redraw()


## Reset nút về trạng thái chờ ban đầu (khi mèo chết hoặc nhấn R).
func reset_mechanism() -> void:
	_retrigger_guard_timer = 0.0
	_release_switch(true)


func _kill_tween() -> void:
	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = null


func _set_press_depth(val: float) -> void:
	_press_depth = clampf(val, 0.0, 1.0)
	_apply_visual_layout()


func _set_reject_offset(val: float) -> void:
	_reject_shake_offset = val
	_apply_visual_layout()


func _apply_visual_layout() -> void:
	var dir_f: float = float(facing_dir)
	var flip: bool = (facing_dir < 0)
	
	if housing_sprite:
		housing_sprite.flip_h = flip
		housing_sprite.position = Vector2(dir_f * 5.0, 0.0)
	
	if bumper_sprite:
		bumper_sprite.flip_h = flip
		var base_x: float = lerpf(11.0, 6.0, _press_depth) * dir_f
		bumper_sprite.position = Vector2(base_x + _reject_shake_offset, 0.0)
		if is_pressed:
			bumper_sprite.modulate = Color(0.62, 1.15, 0.72, 1.0)
		else:
			bumper_sprite.modulate = Color.WHITE
	
	if collision_shape:
		var col_w: float = 12.0
		var pts := PackedVector2Array([
			Vector2(0.0, -26.0),
			Vector2(dir_f * col_w, -8.0),
			Vector2(dir_f * col_w, 16.0),
			Vector2(0.0, 16.0),
		])
		if collision_shape.shape is ConvexPolygonShape2D:
			(collision_shape.shape as ConvexPolygonShape2D).points = pts
		else:
			var poly := ConvexPolygonShape2D.new()
			poly.points = pts
			collision_shape.shape = poly
		collision_shape.position = Vector2.ZERO
	
	if impact_shape and impact_shape.shape is RectangleShape2D:
		(impact_shape.shape as RectangleShape2D).size = Vector2(18.0, 26.0)
		impact_shape.position = Vector2(dir_f * 13.0, 3.0)


func _draw() -> void:
	var dir_f: float = float(facing_dir)
	# Vẽ đèn báo trạng thái nhỏ gọn trên phần ngàm thép trên cùng của nút
	var lamp_pos := Vector2(dir_f * 4.0 - 2.0, -15.0)
	draw_rect(Rect2(lamp_pos - Vector2(1, 1), Vector2(6, 5)), Color(0.08, 0.06, 0.09, 0.95), true)
	
	var lamp_col := Color(0.92, 0.24, 0.22, 1.0) # Đỏ chờ húc
	if is_pressed:
		if _in_warning:
			var pulse: bool = sin(Time.get_ticks_msec() * 0.032) >= 0.0
			lamp_col = Color(1.0, 0.95, 0.85, 1.0) if pulse else Color(1.0, 0.30, 0.24, 1.0)
		elif _remaining_ratio < 0.45:
			lamp_col = Color(0.98, 0.80, 0.28, 1.0)
		else:
			lamp_col = Color(0.28, 0.94, 0.48, 1.0)
	draw_rect(Rect2(lamp_pos, Vector2(4, 3)), lamp_col, true)


## Vẽ ống/dây dẫn tín hiệu ngầm dọc chân tường nối từ nút sang cửa sập để người chơi đọc được ngay mối liên kết.
func _draw_connection_wires() -> void:
	if not show_connection_wire or wire_drawer == null:
		return
	
	var pipe_outer := Color(0.12, 0.10, 0.14, 0.92)
	var pipe_inner := Color(0.32, 0.34, 0.40, 0.85)
	var wire_col := Color(0.62, 0.20, 0.18, 0.72)
	if is_pressed:
		if _in_warning:
			var pulse: bool = sin(Time.get_ticks_msec() * 0.032) >= 0.0
			wire_col = Color(1.0, 0.92, 0.75, 0.95) if pulse else Color(1.0, 0.32, 0.24, 0.95)
		elif _remaining_ratio < 0.45:
			wire_col = Color(0.98, 0.80, 0.28, 0.95)
		else:
			wire_col = Color(0.30, 0.95, 0.50, 0.95)
	
	for gate in target_gates:
		if gate == null or not is_instance_valid(gate):
			continue
		var gate_local: Vector2 = wire_drawer.to_local(gate.global_position)
		var gate_housing_pt := Vector2(gate_local.x, gate_local.y - gate.gate_height * 0.5 + 2.0)
		var start_pt := Vector2(float(facing_dir) * 4.0, -14.0)
		var pipe_y: float = minf(start_pt.y - 8.0, gate_housing_pt.y)
		# Đi lên dọc tường gạch rồi chạy ngang thẳng vào hộp trần cửa sập (không bị chuột/thùng che khuất)
		var pts := PackedVector2Array([
			start_pt,
			Vector2(start_pt.x, pipe_y),
			Vector2(gate_housing_pt.x, pipe_y),
			gate_housing_pt,
		])
		wire_drawer.draw_polyline(pts, pipe_outer, 4.0, false)
		wire_drawer.draw_polyline(pts, pipe_inner, 2.0, false)
		wire_drawer.draw_polyline(pts, wire_col, 1.0, false)


func _spawn_impact_burst(heavy: bool) -> void:
	if not get_parent():
		return
	var parent_node: Node = get_parent()
	var count: int = 6 if heavy else 3
	for i in range(count):
		var puff := SwitchImpactPuff.new()
		if smoke_texture:
			puff.texture = smoke_texture
			puff.hframes = 6
			puff.frame = i % 6
			puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		puff.z_index = z_index + 2
		var spread_y: float = randf_range(-55.0, 35.0) if heavy else randf_range(-25.0, 20.0)
		var speed_x: float = randf_range(35.0, 95.0) if heavy else randf_range(18.0, 42.0)
		puff.velocity = Vector2(float(facing_dir) * speed_x, spread_y)
		puff.base_scale = randf_range(0.38, 0.56) if heavy else randf_range(0.24, 0.34)
		puff.lifetime = randf_range(0.22, 0.38) if heavy else randf_range(0.16, 0.24)
		puff.tint = Color(0.75, 1.0, 0.80, 0.85) if heavy else Color(1.0, 0.72, 0.45, 0.75)
		parent_node.add_child(puff)
		puff.global_position = global_position + Vector2(float(facing_dir) * 12.0, randf_range(-10.0, 10.0))


class SwitchImpactPuff extends Sprite2D:
	var velocity: Vector2 = Vector2.ZERO
	var base_scale: float = 0.4
	var lifetime: float = 0.28
	var tint: Color = Color.WHITE
	var _age: float = 0.0
	
	func _ready() -> void:
		scale = Vector2.ONE * (base_scale * 0.5)
		modulate = tint
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		var t: float = _age / lifetime
		velocity = velocity.lerp(Vector2.ZERO, delta * 7.0)
		global_position += velocity * delta
		scale = Vector2.ONE * lerpf(base_scale * 0.5, base_scale * 1.25, t)
		modulate.a = lerpf(tint.a, 0.0, t * t)
