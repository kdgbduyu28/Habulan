extends Skill
## Rain bolts on an area around the nearest enemy (or ahead of you).


func cast() -> void:
	remaining = cooldown()
	Audio.sfx("skill", hero.global_position)
	var target := hero.nearest_enemy(12.0)
	_perform(target)


func _perform(target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.3)
	var at := forward_point(5.0)
	if target != null:
		hero.face(target.global_position)
		at = target.global_position
	var ticks := int(def.ticks) + int(bonus("ticks"))
	AreaEffect.spawn(world(), at, float(def.radius), ticks, float(def.tick_interval), damage_mult(),
		hero, Color(0.55, 0.85, 0.5, 0.3), true)
