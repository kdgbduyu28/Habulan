extends Skill
## Drop a snare in front of you. The first enemy (3 at max rank) to step in is rooted and hurt.


func _perform(_target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.25)
	var trap := Trap.new()
	trap.radius = float(def.radius)
	trap.lifetime = float(def.lifetime)
	trap.root_time = float(def.root)
	trap.mult = damage_mult()
	trap.catches = int(bonus("catches", 1.0))
	trap.explodes = hero.has_legendary("bitag_explodes")
	trap.hero = hero
	trap.position = forward_point(1.5) # the dungeon/overworld root sits at the origin
	world().add_child(trap)


class Trap extends Node3D:
	var radius := 1.6
	var lifetime := 10.0
	var root_time := 2.5
	var mult := 1.2
	var catches := 1
	var explodes := false
	var hero: Hero
	var _caught: Array = []

	func _ready() -> void:
		Fx.disc(self, global_position, radius, Color(0.55, 0.4, 0.2, 0.55), lifetime)
		Fx.ring(self, global_position, radius, Color(0.9, 0.75, 0.4, 0.8), 0.3)

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0 or hero == null or not is_instance_valid(hero):
			queue_free()
			return
		for e in hero.enemies_within(global_position, radius):
			if e in _caught:
				continue
			_caught.append(e)
			e.root(root_time)
			hero.deal(e, mult)
			if explodes:
				Fx.ring(get_parent(), global_position, 3.0, Color(1.0, 0.6, 0.2, 0.85), 0.3)
				for o in hero.enemies_within(global_position, 3.0):
					if o != e:
						hero.deal(o, mult * 1.25)
			if _caught.size() >= catches:
				queue_free()
				return
