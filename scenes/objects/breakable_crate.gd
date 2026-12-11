@tool
extends StaticBody2D
class_name BreakableCrate

## Hai loại thùng phá hủy chuẩn theo game nguyên tác Öoo.
enum CrateType {
	PERMANENT,  ## Vỡ vĩnh viễn cho tới khi Mèo chết hoặc reset phòng
	RESPAWNING, ## Vỡ tạm thời và tự hồi phục sau thời gian cooldown
}

signal broken
signal respawned

const CRATE_SIZE: float = 32.0
const HALF_SIZE: float = 16.0
const FLASH_SHADER_CODE: String = """
shader_type canvas_item;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash_amount);
}
"""

@export var crate_type: CrateType = CrateType.PERMANENT:
	set(value):
		crate_type = value
		queue_redraw()

@export_group("Respawn Settings")
## Thời gian chờ (giây) trước khi thùng loại RESPAWNING hồi phục lại.
@export_range(0.5, 15.0, 0.1) var respawn_time: float = 3.0
## Khoảng thời gian cuối (giây) viền cooldown nhấp nháy cảnh báo sắp nghiền/hồi phục.
@export_range(0.1, 2.0, 0.05) var warning_time: float = 0.6
@export var cooldown_border_color: Color = Color(0.98, 0.85, 0.42, 0.95)
@export var warning_border_color: Color = Color(1.0, 0.34, 0.26, 1.0)
@export var ghost_outline_color: Color = Color(0.92, 0.78, 0.54, 0.28)
## Số nét đứt đều nhau trên mỗi cạnh (tổng số nhịp tick-tock = dashes_per_side * 4).
@export_range(2, 6, 1) var dashes_per_side: int = 4:
	set(value):
		dashes_per_side = value
		queue_redraw()
## Tỷ lệ độ dài nét so với mỗi ô chia (0.55..0.75 cho nét đứt rõ gọn).
@export_range(0.35, 0.85, 0.05) var dash_fill_ratio: float = 0.62:
	set(value):
		dash_fill_ratio = value
		queue_redraw()

@export_group("Destruction VFX")
@export var debris_texture: Texture2D = preload("res://assets/sprites/crate_debris.png")
@export var smoke_texture: Texture2D = preload("res://assets/Sewers/32x32/animations/fx/smoke.png")
@export_range(4, 16, 1) var debris_count: int = 8

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var is_broken: bool = false
var _is_respawning: bool = false
var _respawn_timer: float = 0.0
var _last_tick_count: int = 0
var _tick_flash_timer: float = 0.0
var _break_generation: int = 0
var _active_tween: Tween = null
var _flash_material: ShaderMaterial = null


func _ready() -> void:
	_ensure_standard_32x32()
	if Engine.is_editor_hint():
		set_physics_process(false)
		queue_redraw()
		return
	
	add_to_group("blast_receivers")
	add_to_group("resettable_crates")
	collision_layer = 1
	collision_mask = 0
	_setup_flash_material()
	set_physics_process(true)
	queue_redraw()


func _ensure_standard_32x32() -> void:
	if sprite:
		sprite.scale = Vector2.ONE
		sprite.position = Vector2.ZERO
	if collision_shape and collision_shape.shape is RectangleShape2D:
		(collision_shape.shape as RectangleShape2D).size = Vector2(CRATE_SIZE, CRATE_SIZE)


func _setup_flash_material() -> void:
	if not sprite:
		return
	var shader := Shader.new()
	shader.code = FLASH_SHADER_CODE
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = shader
	_flash_material.set_shader_parameter("flash_amount", 0.0)
	sprite.material = _flash_material


func _set_flash(amount: float) -> void:
	if _flash_material:
		_flash_material.set_shader_parameter("flash_amount", clampf(amount, 0.0, 1.0))


func _kill_active_tween() -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _is_respawning:
		return
	
	_respawn_timer = maxf(0.0, _respawn_timer - delta)
	if _tick_flash_timer > 0.0:
		_tick_flash_timer = maxf(0.0, _tick_flash_timer - delta)
	
	var progress: float = clampf(1.0 - (_respawn_timer / maxf(0.01, respawn_time)), 0.0, 1.0)
	var total_ticks: int = dashes_per_side * 4
	var current_ticks: int = clampi(int(floor(progress * float(total_ticks))), 0, total_ticks)
	if current_ticks > _last_tick_count:
		_last_tick_count = current_ticks
		_tick_flash_timer = 0.085
	
	_update_respawn_ghost_preview()
	queue_redraw()
	
	if _respawn_timer <= 0.0:
		_complete_respawn()


## Phá vỡ thùng gỗ (và đồng loạt toàn bộ dãy/cụm thùng cùng loại đặt sát cạnh 4 hướng) khi trúng sóng nổ.
func on_blast_hit(blast_origin: Vector2) -> void:
	if is_broken:
		return
	
	var cluster: Array[BreakableCrate] = _collect_connected_cluster()
	for crate in cluster:
		crate._break_single(blast_origin)


## Tìm toàn bộ dãy/cụm thùng cùng loại dính liền nhau theo 4 hướng (trên/dưới/trái/phải) bằng BFS.
func _collect_connected_cluster() -> Array[BreakableCrate]:
	var cluster: Array[BreakableCrate] = [self]
	if not get_tree():
		return cluster
	
	var candidates: Array[BreakableCrate] = []
	for node in get_tree().get_nodes_in_group("resettable_crates"):
		if node != self and node is BreakableCrate and is_instance_valid(node):
			var other: BreakableCrate = node as BreakableCrate
			if not other.is_broken and other.crate_type == crate_type:
				candidates.append(other)
	
	var visited := {self: true}
	var queue: Array[BreakableCrate] = [self]
	var head: int = 0
	
	while head < queue.size():
		var current: BreakableCrate = queue[head]
		head += 1
		for other in candidates:
			if visited.has(other):
				continue
			if _are_orthogonally_adjacent(current, other):
				visited[other] = true
				queue.append(other)
				cluster.append(other)
	
	return cluster


## Kiểm tra 2 thùng 32x32 có đặt sát cạnh nhau theo 4 hướng ngang/dọc hay không (không tính chạm góc chéo).
func _are_orthogonally_adjacent(a: BreakableCrate, b: BreakableCrate) -> bool:
	var dx: float = absf(a.global_position.x - b.global_position.x)
	var dy: float = absf(a.global_position.y - b.global_position.y)
	var is_horizontal_neighbor: bool = dx >= 24.0 and dx <= 34.0 and dy <= 4.0
	var is_vertical_neighbor: bool = dy >= 24.0 and dy <= 34.0 and dx <= 4.0
	return is_horizontal_neighbor or is_vertical_neighbor


## Thực thi chu trình phá vỡ cho từng thùng trong cụm (gọi đồng loạt cùng 1 khung hình).
func _break_single(blast_origin: Vector2) -> void:
	if is_broken:
		return
	
	is_broken = true
	_is_respawning = false
	_respawn_timer = 0.0
	_break_generation += 1
	var my_gen: int = _break_generation
	
	# Tắt va chạm ngay lập tức để lực hất của bom không bị chặn lại.
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	
	broken.emit()
	_kill_active_tween()
	
	# Pha 1a: Lóe trắng ngắn + giật nảy theo hướng sóng nổ (hit-flash punchy như Öoo).
	var blast_dir: Vector2 = global_position - blast_origin
	if blast_dir.length_squared() < 0.01:
		blast_dir = Vector2.UP
	else:
		blast_dir = blast_dir.normalized()
	
	if sprite:
		sprite.visible = true
		sprite.modulate = Color.WHITE
		_set_flash(1.0)
		sprite.position = blast_dir * 2.0
		sprite.scale = Vector2(1.12, 0.9)
	
	_active_tween = create_tween()
	_active_tween.tween_interval(0.055)
	await _active_tween.finished
	
	# Nếu phòng đã được reset trong lúc đang chạy hit-flash thì hủy phần sau.
	if my_gen != _break_generation or not is_inside_tree():
		return
	
	# Pha 1b: Vỡ tung thành mảnh gỗ bay theo hướng sóng nổ + làn khói bụi.
	if sprite:
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2.ONE
		_set_flash(0.0)
		sprite.visible = false
	
	_spawn_debris_burst(blast_origin)
	_spawn_smoke_puff(1.0)
	
	# Pha 2: Nếu là thùng hồi phục thì bắt đầu chạy vòng viền cooldown.
	if crate_type == CrateType.RESPAWNING:
		_respawn_timer = maxf(0.1, respawn_time)
		_last_tick_count = 0
		_tick_flash_timer = 0.0
		_is_respawning = true
		queue_redraw()


## Cập nhật bóng mờ cảnh báo nhẹ bên trong khung ở giai đoạn sát lúc hồi phục.
func _update_respawn_ghost_preview() -> void:
	if not sprite:
		return
	if _respawn_timer <= warning_time:
		var pulse_speed: float = lerpf(16.0, 34.0, 1.0 - (_respawn_timer / maxf(0.01, warning_time)))
		var blink: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * pulse_speed)
		sprite.visible = true
		sprite.scale = Vector2.ONE
		sprite.position = Vector2.ZERO
		sprite.modulate = Color(1.0, 0.92, 0.85, lerpf(0.12, 0.42, blink))
		_set_flash(0.35 * blink)
	else:
		sprite.visible = false
		_set_flash(0.0)


## Hoàn tất hồi phục: kiểm tra nghiền đối tượng bên trong ô 32x32, bật lại va chạm và chạy pop-in.
func _complete_respawn() -> void:
	_is_respawning = false
	_respawn_timer = 0.0
	is_broken = false
	
	var crushed_player: CatPlayer = _handle_respawn_overlap_crush()
	
	if collision_shape:
		collision_shape.disabled = false
	
	queue_redraw()
	
	if sprite:
		sprite.visible = true
		sprite.position = Vector2.ZERO
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(0.52, 0.52)
		_set_flash(0.95)
	
	_kill_active_tween()
	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_method(_set_flash, 0.95, 0.0, 0.14)
	_active_tween.tween_property(sprite, "scale", Vector2(1.15, 0.87), 0.075).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.chain().tween_property(sprite, "scale", Vector2(0.95, 1.06), 0.055).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.chain().tween_property(sprite, "scale", Vector2.ONE, 0.055).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	_spawn_smoke_puff(0.65)
	respawned.emit()
	
	if crushed_player and is_instance_valid(crushed_player):
		crushed_player.die()


## Kiểm tra thực thể chồng lấp trong vùng lõi 26x26 khi thùng hồi phục:
## - CatPlayer: bị nghiền chết (trả về để gọi die()).
## - YarnBomb: bị hủy sạch và trả slot về cooldown để không kẹt slot.
## - Enemies (GiantRat): đẩy nhẹ ra mép ngoài để tránh kẹt trong tường.
func _handle_respawn_overlap_crush() -> CatPlayer:
	var crushed_player: CatPlayer = null
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space_state:
		var query := PhysicsShapeQueryParameters2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(26.0, 26.0)
		query.shape = box
		query.transform = global_transform
		query.collision_mask = 2 | 4 # Layer 2: Player, Layer 3: YarnBomb
		query.collide_with_bodies = true
		query.collide_with_areas = false
		
		var hits: Array[Dictionary] = space_state.intersect_shape(query, 12)
		for hit in hits:
			var collider = hit.get("collider")
			if not is_instance_valid(collider):
				continue
			if collider is CatPlayer:
				crushed_player = collider
			elif collider is YarnBomb:
				if collider.has_method("cancel_by_crush"):
					collider.cancel_by_crush()
				elif not collider.is_exploding:
					collider.exploded.emit()
					collider.queue_free()
	
	# GiantRat có collision_layer = 0 lúc đi tuần nên kiểm tra thêm theo nhóm "enemies".
	if get_tree():
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or not (enemy is Node2D):
				continue
			var diff: Vector2 = enemy.global_position - global_position
			if absf(diff.x) < 22.0 and absf(diff.y) < 22.0:
				var push_dir: float = 1.0 if diff.x >= 0.0 else -1.0
				enemy.global_position.x = global_position.x + push_dir * 28.0
	
	return crushed_player


## Đặt lại thùng về trạng thái nguyên vẹn ban đầu (gọi khi Mèo chết hoặc nhấn R reset phòng).
func reset_crate() -> void:
	_break_generation += 1
	_kill_active_tween()
	is_broken = false
	_is_respawning = false
	_respawn_timer = 0.0
	_last_tick_count = 0
	_tick_flash_timer = 0.0
	
	if collision_shape:
		collision_shape.set_deferred("disabled", false)
	
	if sprite:
		sprite.visible = true
		sprite.position = Vector2.ZERO
		sprite.scale = Vector2.ONE
		sprite.modulate = Color.WHITE
		_set_flash(0.0)
	
	queue_redraw()


## Sinh 6-8 mảnh gỗ pixel văng theo hướng sóng nổ có trọng lực và độ xoay.
func _spawn_debris_burst(blast_origin: Vector2) -> void:
	if not debris_texture or not get_parent():
		return
	
	var base_dir: Vector2 = global_position - blast_origin
	if base_dir.length_squared() < 1.0:
		base_dir = Vector2.UP
	else:
		base_dir = base_dir.normalized()
	
	var parent_node: Node = get_parent()
	for i in range(debris_count):
		var piece := CrateDebrisPiece.new()
		piece.texture = debris_texture
		piece.hframes = 8
		piece.frame = i % 8
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		piece.z_index = z_index + 2
		
		# Phân bố điểm xuất phát đều khắp 4 góc phần tư của khối 32x32.
		var angle_slot: float = (TAU / float(debris_count)) * float(i) + randf_range(-0.3, 0.3)
		var local_offset := Vector2(cos(angle_slot), sin(angle_slot)) * randf_range(4.0, 11.0)
		
		var radial: Vector2 = local_offset.normalized()
		var launch_dir: Vector2 = (base_dir * 0.65 + radial * 0.65).normalized()
		var speed: float = randf_range(75.0, 155.0)
		var vel := launch_dir * speed
		vel.y = minf(vel.y, -40.0) - randf_range(55.0, 125.0)
		
		piece.velocity = vel
		piece.gravity_accel = randf_range(440.0, 540.0)
		piece.angular_velocity = randf_range(-13.0, 13.0)
		if absf(piece.angular_velocity) < 3.5:
			piece.angular_velocity = 5.5 * (1.0 if (i % 2 == 0) else -1.0)
		piece.lifetime = randf_range(0.45, 0.72)
		parent_node.add_child(piece)
		piece.global_position = global_position + local_offset


## Sinh cụm khói/bụi pixel gọn gàng khi nổ vỡ hoặc hồi phục.
func _spawn_smoke_puff(intensity: float = 1.0) -> void:
	if not get_parent():
		return
	var parent_node: Node = get_parent()
	var puff_count: int = 4 if intensity >= 0.9 else 3
	for i in range(puff_count):
		var puff := CrateDustPuff.new()
		if smoke_texture:
			puff.texture = smoke_texture
			puff.hframes = 6
			puff.frame = i % 6
			puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		puff.z_index = z_index + 1
		var ang: float = (TAU / float(puff_count)) * float(i) + randf_range(-0.35, 0.35)
		var spawn_pos: Vector2 = global_position + Vector2(cos(ang), sin(ang)) * randf_range(3.0, 8.0)
		puff.velocity = Vector2(cos(ang), sin(ang)) * randf_range(16.0, 34.0) + Vector2(0.0, -14.0)
		puff.base_scale = randf_range(0.32, 0.48) * intensity
		puff.lifetime = randf_range(0.24, 0.38)
		parent_node.add_child(puff)
		puff.global_position = spawn_pos


func _draw() -> void:
	var border_radius: float = HALF_SIZE - 1.0
	var segments: Array = _get_clock_dash_segments(border_radius)
	
	# Chỉ hiển thị viền nhận diện trong Godot Editor cho loại RESPAWNING; vào game giống hệt nhau khi còn nguyên.
	if Engine.is_editor_hint():
		if crate_type == CrateType.RESPAWNING:
			for seg in segments:
				draw_line(seg[0], seg[1], Color(0.25, 0.85, 1.0, 0.95), 2.0, false)
		return
	
	if not _is_respawning:
		return
	
	var total_ticks: int = segments.size()
	var active_ticks: int = clampi(_last_tick_count, 0, total_ticks)
	var in_warning: bool = _respawn_timer <= warning_time
	
	# 1. Nền tối nhẹ bên trong ô 32x32 để viền nét đứt nổi bật trên nền cống ngầm.
	draw_rect(Rect2(-HALF_SIZE + 1.0, -HALF_SIZE + 1.0, CRATE_SIZE - 2.0, CRATE_SIZE - 2.0), Color(0.10, 0.07, 0.09, 0.24), true)
	
	# 2. Xác định màu nét đã sáng (chớp cảnh báo đỏ/trắng ở 0.6s cuối).
	var active_color: Color = cooldown_border_color
	if in_warning:
		var pulse_speed: float = lerpf(18.0, 38.0, 1.0 - (_respawn_timer / maxf(0.01, warning_time)))
		var flash_on: bool = sin(Time.get_ticks_msec() * 0.001 * pulse_speed) >= 0.0
		active_color = Color.WHITE if flash_on else warning_border_color
	
	# 3. Vẽ từng nét đứt rời theo nhịp tick-tock quanh 4 cạnh (bắt đầu từ vị trí 12 giờ, thuận chiều kim đồng hồ).
	for i in range(total_ticks):
		var a: Vector2 = segments[i][0]
		var b: Vector2 = segments[i][1]
		
		# Lót bóng tối mảnh cho tất cả các nét để dễ đọc trên mọi nền.
		draw_line(a, b, Color(0.12, 0.08, 0.10, 0.78), 3.0, false)
		
		if i < active_ticks:
			var is_newest_tick: bool = (i == active_ticks - 1) and (_tick_flash_timer > 0.0)
			if is_newest_tick:
				# Nét vừa bật sáng lóe trắng và hơi dày lên thoáng qua để tạo nhịp "tích-tắc".
				draw_line(a, b, Color.WHITE, 3.0, false)
			else:
				draw_line(a, b, active_color, 2.0, false)
		else:
			draw_line(a, b, ghost_outline_color, 2.0, false)


## Tạo danh sách các đoạn nét đứt đối xứng trên 4 cạnh, sắp xếp theo chiều kim đồng hồ từ đỉnh 12 giờ.
func _get_clock_dash_segments(r: float) -> Array:
	var n: int = maxi(2, dashes_per_side)
	var ratio: float = clampf(dash_fill_ratio, 0.2, 0.9)
	var margin: float = (1.0 - ratio) * 0.5
	
	var edges: Array = [
		[Vector2(-r, -r), Vector2(r, -r)], # Top (trái -> phải)
		[Vector2(r, -r), Vector2(r, r)],   # Right (trên -> dưới)
		[Vector2(r, r), Vector2(-r, r)],   # Bottom (phải -> trái)
		[Vector2(-r, r), Vector2(-r, -r)], # Left (dưới -> trên)
	]
	
	var raw_segments: Array = []
	for edge in edges:
		var start_p: Vector2 = edge[0]
		var end_p: Vector2 = edge[1]
		for k in range(n):
			var t0: float = (float(k) + margin) / float(n)
			var t1: float = (float(k) + 1.0 - margin) / float(n)
			raw_segments.append([start_p.lerp(end_p, t0), start_p.lerp(end_p, t1)])
	
	# Xoay danh sách để nét đầu tiên bắt đầu từ đỉnh 12 giờ (nửa phải cạnh trên) đi thuận chiều kim đồng hồ.
	var total: int = raw_segments.size()
	var start_idx: int = n / 2
	var ordered: Array = []
	for i in range(total):
		ordered.append(raw_segments[(start_idx + i) % total])
	return ordered


## Mảnh gỗ vỡ bay theo vật lý nhẹ sau khi thùng nổ.
class CrateDebrisPiece extends Sprite2D:
	var velocity: Vector2 = Vector2.ZERO
	var gravity_accel: float = 480.0
	var angular_velocity: float = 0.0
	var lifetime: float = 0.55
	var _age: float = 0.0
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		velocity.y += gravity_accel * delta
		global_position += velocity * delta
		rotation += angular_velocity * delta
		
		var remain_ratio: float = 1.0 - (_age / lifetime)
		if remain_ratio < 0.35:
			var fade: float = remain_ratio / 0.35
			modulate.a = fade
			scale = Vector2.ONE * lerpf(0.45, 1.0, fade)


## Làn bụi/khói nhỏ bung ra khi thùng vỡ hoặc hồi phục.
class CrateDustPuff extends Sprite2D:
	var velocity: Vector2 = Vector2.ZERO
	var base_scale: float = 0.4
	var lifetime: float = 0.3
	var _age: float = 0.0
	
	func _ready() -> void:
		scale = Vector2.ONE * (base_scale * 0.5)
		modulate = Color(0.88, 0.80, 0.72, 0.82)
	
	func _process(delta: float) -> void:
		_age += delta
		if _age >= lifetime:
			queue_free()
			return
		var t: float = _age / lifetime
		velocity = velocity.lerp(Vector2(0.0, -8.0), delta * 6.0)
		global_position += velocity * delta
		scale = Vector2.ONE * lerpf(base_scale * 0.6, base_scale * 1.35, t)
		modulate.a = lerpf(0.82, 0.0, t * t)
