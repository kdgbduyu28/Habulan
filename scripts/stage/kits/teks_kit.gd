class_name TeksKit
extends HeroKit
## Boy Teks & Trumpo: homing teks cards, Spinning Defense (orbiting tops that block shots),
## Trumpo Storm (bouncing tops across the visible ground).

const TOP_GRAVITY := 1400.0
const TOP_BOUNCE := 560.0

var _defense: Zone


func _fire(aim: Vector2) -> void:
	var a: Dictionary = abilities.get("shoot", {})
	fire_volley(aim, a, {
		"speed": a.get("speed", 900), "lifetime": a.get("lifetime", 1.1),
		"homing": a.get("homing", 3.0), "radius": 10, "texture_id": "card",
		"spin": 18.0})


func _do_skill() -> void:
	var a: Dictionary = abilities.get("skill", {})
	if _defense != null and is_instance_valid(_defense):
		_defense.queue_free()
	_defense = Zone.spawn(fx_root, hero.global_position, {
		"duration": float(a.get("duration", 4.0)), "tick": 0.05,
		"per_target": float(a.get("per_target", 0.3)), "style": "tops", "follow": hero,
		"offset": Vector2(0, -50), "orbit_count": int(a.get("tops", 3)),
		"orbit_radius": float(a.get("radius", 70)), "top_radius": 16.0, "orbit_speed": 5.0,
		"blocks_shots": bool(a.get("blocks_shots", true)),
		"damage_fn": func() -> int: return damage(float(a.get("mult", 0.6)), "skill")})


func _do_special() -> void:
	var a: Dictionary = abilities.get("special", {})
	var n := int(a.get("tops", 6))
	var left := hero.global_position.x - 640.0
	var width := 1280.0
	if camera != null and "left" in camera and camera.has_method("view_w"):
		left = float(camera.left)
		width = float(camera.view_w())
	for i in n:
		var x := left + width * (float(i) + 0.5) / float(n)
		var dir := Vector2(1.0 if i % 2 == 0 else -1.0, -0.2 - 0.1 * float(i % 3)).normalized()
		Projectile.spawn(fx_root, Vector2(x, hero.global_position.y - 40.0), dir, {
			"damage": damage(float(a.get("mult", 1.2)), "special"), "speed": 320,
			"gravity": TOP_GRAVITY, "lifetime": float(a.get("duration", 3.0)), "pierce": -1,
			"bounce": true, "bounce_v": TOP_BOUNCE, "rehit": float(a.get("per_target", 0.3)),
			"radius": 20, "texture_id": "top", "spin": 20.0, "follow_camera": true}, "hero")
