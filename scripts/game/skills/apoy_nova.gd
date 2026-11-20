extends Skill
## A ring of fire bursts out around you.


func _perform(_target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.35)
	later(0.25, _burst)
	if hero.has_legendary("nova_echo"):
		later(1.05, _burst)


func _burst() -> void:
	if hero.dead:
		return
	var radius := float(def.radius) + bonus("radius")
	Fx.ring(world(), hero.global_position, radius, Color(1.0, 0.45, 0.15, 0.85), 0.4)
	Fx.disc(world(), hero.global_position, radius, Color(1.0, 0.35, 0.1, 0.25), 0.4)
	hit_area(hero.global_position, radius, damage_mult())
	var cam := hero.camera()
	if cam != null:
		cam.shake(0.18, 0.2)
