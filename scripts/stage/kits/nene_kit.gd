class_name NeneKit
extends HeroKit
## Nene Tirador: rapid slingshot marbles, Scatter (5-marble fan), Garlic Shot (big piercing
## bulb, double damage vs aswang).


func _shoot_spec() -> Dictionary:
	var a: Dictionary = abilities.get("shoot", {})
	return {"speed": a.get("speed", 1300), "lifetime": a.get("lifetime", 0.9),
		"radius": 8, "texture_id": "marble"}


func _fire(aim: Vector2) -> void:
	fire_volley(aim, abilities.get("shoot", {}), _shoot_spec())


func _do_skill() -> void:
	var a: Dictionary = abilities.get("skill", {})
	var s := _shoot_spec()
	var at := muzzle()
	for ang in spread_angles(int(a.get("count", 5)), float(a.get("spread_deg", 20))):
		s["damage"] = damage(float(a.get("mult", 0.9)), "skill")
		Projectile.spawn(fx_root, at, hero.aim.rotated(ang), s, "hero")


func _do_special() -> void:
	var a: Dictionary = abilities.get("special", {})
	Projectile.spawn(fx_root, muzzle(), hero.aim, {
		"damage": damage(float(a.get("mult", 6.0)), "special"),
		"speed": a.get("speed", 1500), "lifetime": 1.6, "pierce": a.get("pierce", -1),
		"tag_bonus": a.get("tag_bonus", {}), "radius": 22, "texture_id": "garlic"}, "hero")
