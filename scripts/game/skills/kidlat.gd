extends Skill
## Chain lightning: hits the nearest enemy, then jumps to the next nearest.


func _perform(target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.0)
	if target == null:
		target = hero.nearest_enemy(10.0)
	if target == null:
		Fx.line(world(), hero.global_position + Vector3(0, 1.2, 0), forward_point(6.0) + Vector3(0, 0.6, 0),
			Color("#bcd6ff"), 0.15)
		return
	var bounces := int(def.bounces) + int(bonus("bounces"))
	if hero.has_legendary("kidlat_extra_chains"):
		bounces += 2
	var hit: Array = []
	var from := hero.global_position + Vector3(0, 1.2, 0)
	var current := target
	for n in bounces + 1:
		if current == null:
			break
		var to: Vector3 = current.global_position + Vector3(0, 0.9, 0)
		Fx.line(world(), from, to, Color("#bcd6ff"), 0.18)
		hero.deal(current, damage_mult())
		hit.append(current)
		from = to
		current = hero.nearest_enemy(float(def.bounce_range), current.global_position, hit) \
			if is_instance_valid(current) else null
