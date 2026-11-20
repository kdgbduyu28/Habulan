extends Skill
## A fan of crossbow bolts.


func _perform(target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.0)
	var count := int(def.count) + int(bonus("count"))
	var spread := deg_to_rad(float(def.spread_deg))
	var aim := hero.face_dir
	if target != null:
		aim = (target.global_position - hero.global_position)
		aim.y = 0.0
		aim = aim.normalized()
	var pierce := 2 if hero.has_legendary("volley_pierce") else 0
	var from := hero.global_position + Vector3(0, 1.1, 0)
	for i in count:
		var t := 0.5 if count == 1 else float(i) / (count - 1)
		var dir := aim.rotated(Vector3.UP, lerpf(-spread * 0.5, spread * 0.5, t))
		Projectile.fire(world(), from + dir * 0.4, dir, 22.0, damage_mult(), hero, pierce, 12.0,
			Color("#ffe1a1"))
