extends State
class_name RatHitState

var rat: GiantRat
var timer: float = 0.0

## Khựng và giật lùi ngắn khi trúng sóng nổ bom len (có chớp trắng ở đầu trạng thái).
func enter(msg: Dictionary = {}) -> void:
	rat = actor as GiantRat
	if rat == null:
		return
	
	timer = rat.hit_duration
	var knock_dir: int = msg.get("knock_dir", -rat.facing_dir)
	rat.velocity.x = knock_dir * rat.hit_knockback_speed
	
	if rat.animated_sprite:
		rat.animated_sprite.position = rat._base_sprite_pos
		rat.animated_sprite.modulate = Color(1.6, 1.6, 1.6)
		rat.animated_sprite.play("hit")

func exit() -> void:
	if rat and rat.animated_sprite:
		rat.animated_sprite.modulate = Color.WHITE

func physics_update(delta: float) -> void:
	if rat == null:
		return
	
	rat.apply_gravity(delta)
	rat.velocity.x = move_toward(rat.velocity.x, 0.0, 360.0 * delta)
	rat.move_and_slide()
	
	timer -= delta
	if rat.animated_sprite and timer < rat.hit_duration * 0.7:
		rat.animated_sprite.modulate = Color.WHITE
	
	if timer <= 0.0:
		fsm.transition_to("idle", {"duration": 0.2})
