extends Skill
## Spin like a trumpo, hitting everything around you a few times. You can keep moving.


func _perform(_target: Node3D) -> void:
	var radius := float(def.radius) + bonus("radius")
	var ticks := int(def.ticks)
	var interval := float(def.tick_interval)
	if hero.anim != null:
		hero.anim.full(def.anim)
	for t in ticks:
		later(interval * t + 0.05, _tick.bind(radius))


func _tick(radius: float) -> void:
	if hero.dead:
		return
	Fx.ring(world(), hero.global_position, radius, Color(1.0, 0.6, 0.3, 0.7), 0.25)
	hit_area(hero.global_position, radius, damage_mult())
	Audio.sfx("slash2", hero.global_position)
	if hero.has_legendary("whirlwind_fire_trail"):
		AreaEffect.spawn(world(), hero.global_position, 1.4, 4, 0.5, 0.25, hero,
			Color(1.0, 0.45, 0.1, 0.45))
