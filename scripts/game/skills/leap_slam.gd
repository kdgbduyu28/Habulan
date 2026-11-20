extends Skill
## Leap at the nearest enemy (up to 7 m) and slam: area damage + stun.

const AIR_TIME := 0.45


func _perform(target: Node3D) -> void:
	var dest := forward_point(4.0)
	if target != null:
		var to: Vector3 = target.global_position - hero.global_position
		to.y = 0.0
		dest = hero.global_position + to - to.normalized() * minf(0.8, to.length())
	if hero.anim != null:
		hero.anim.full(def.anim)
	hero.leap_to(dest, AIR_TIME)
	later(AIR_TIME, _land)


func _land() -> void:
	if hero.dead:
		return
	var radius := float(def.radius)
	Fx.ring(world(), hero.global_position, radius, Color(0.9, 0.7, 0.4, 0.8), 0.35)
	hit_area(hero.global_position, radius, damage_mult(), float(def.stun) + bonus("stun"))
	var cam := hero.camera()
	if cam != null:
		cam.shake(0.25, 0.25)
	Audio.sfx("hit", hero.global_position)
	if hero.has_legendary("slam_aftershock"):
		later(0.6, _aftershock)


func _aftershock() -> void:
	if hero.dead:
		return
	Fx.ring(world(), hero.global_position, 4.0, Color(0.9, 0.5, 0.3, 0.7), 0.4)
	hit_area(hero.global_position, 4.0, damage_mult() * 0.55)
