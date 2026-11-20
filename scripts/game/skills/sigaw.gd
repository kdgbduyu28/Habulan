extends Skill
## War cry: +30% power for 6 s. Max rank also heals 15% max HP.


func _perform(_target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.6)
	hero.buff_power(float(def.power_bonus), float(def.duration))
	Fx.ring(world(), hero.global_position, 4.0, Color(1.0, 0.75, 0.2, 0.8), 0.5)
	Fx.float_text(world(), hero.global_position, "SIGAW!", Color("#ffcc55"))
	var heal := bonus("heal")
	if heal > 0.0:
		hero.heal(hero.stats.max_hp * heal)
