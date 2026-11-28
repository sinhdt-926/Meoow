extends State
class_name RatTelegraphState

var rat: GiantRat
var timer: float = 0.0
var charge_dir: int = -1

## Khóa hướng mục tiêu, dừng di chuyển và phát animation lấy đà báo hiệu cú húc.
func enter(_msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	if rat == null:
		return
	
	timer = rat.telegraph_duration
	rat.velocity.x = 0.0
	
	var player: CatPlayer = rat.get_player()
	if player:
		charge_dir = 1 if player.global_position.x >= rat.global_position.x else -1
	else:
		charge_dir = rat.facing_dir
	rat.set_facing(charge_dir)
	
	if rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color.WHITE
		rat.animated_sprite.play("telegraph")

func exit() -> void:
	if rat and rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color.WHITE

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	rat.velocity.x = 0.0
	rat.move_and_slide()
	
	timer -= delta
	
	# Rung nhẹ và ánh đỏ ở nửa cuối giai đoạn lấy đà để tăng độ dễ đọc (Staging / Anticipation).
	if rat.animated_sprite:
		if timer < rat.telegraph_duration * 0.45:
			var shake_x: float = sin(timer * 75.0) * 1.5
			rat.animated_sprite.position = rat._base_sprite_pos + Vector2(shake_x, 0.0)
			rat.animated_sprite.modulate = Color(1.18, 0.85, 0.85)
		else:
			rat.animated_sprite.position = rat._base_sprite_pos
			rat.animated_sprite.modulate = Color.WHITE
	
	if timer <= 0.0:
		fsm.transition_to("charge", {"dir": charge_dir})
