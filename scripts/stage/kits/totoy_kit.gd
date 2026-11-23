class_name TotoyKit
extends HeroKit
## Totoy Patintero: thrown tsinelas (arcing, pierces 1), Shield Bash (dash + frontal block),
## Patintero Line (chalk zone: enemies inside are hit and pushed out, he takes half damage).

const LINE_HEIGHT := 300.0

var _line: Zone


func _fire(aim: Vector2) -> void:
	var a: Dictionary = abilities.get("shoot", {})
	fire_volley(aim, a, {
		"speed": a.get("speed", 700), "gravity": a.get("gravity", 900),
		"lifetime": a.get("lifetime", 0.6), "pierce": a.get("pierce", 1),
		"radius": 16, "texture_id": "tsinelas", "spin": 14.0 * hero.facing})


func _do_skill() -> void:
	var a: Dictionary = abilities.get("skill", {})
	var t := float(a.get("dash_time", 0.25))
	hero.start_dash(float(a.get("dash", 260)) / t * hero.facing, t)
	hero.block_front_t = float(a.get("block", 0.8))
	Zone.spawn(fx_root, hero.global_position, {
		"duration": t, "tick": 0.05, "per_target": 1.0, "style": "none",
		"size": Vector2(110, 90), "offset": Vector2(60, -48), "follow": hero,
		"knockback": float(a.get("knockback", 500)), "blocks_shots": true,
		"damage_fn": func() -> int: return damage(float(a.get("mult", 2.5)), "skill")})


func _do_special() -> void:
	var a: Dictionary = abilities.get("special", {})
	if _line != null and is_instance_valid(_line):
		_line.queue_free()
	var w := float(a.get("width", 320))
	_line = Zone.spawn(fx_root, hero.global_position + Vector2(0, -LINE_HEIGHT * 0.5 + 20.0), {
		"duration": float(a.get("duration", 5.0)), "tick": float(a.get("tick", 0.25)),
		"per_target": 0.0, "size": Vector2(w, LINE_HEIGHT), "push_out": 140.0, "style": "rect",
		"damage_fn": func() -> int: return damage(float(a.get("mult", 0.8)), "special")})


func _tick(_delta: float) -> void:
	if _line == null or not is_instance_valid(_line) or _line.is_queued_for_deletion():
		_line = null
		if hero != null and not hero.dead:
			hero.damage_taken_mult = 1.0
		return
	var a: Dictionary = abilities.get("special", {})
	var inside := absf(hero.global_position.x - _line.centre_x()) <= float(a.get("width", 320)) * 0.5
	hero.damage_taken_mult = float(a.get("damage_taken", 0.5)) if inside else 1.0
