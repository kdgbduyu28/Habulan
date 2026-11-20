extends Brain
## Duwende: chase in a crowd, spread out around the hero, punch.


func physics(_delta: float) -> void:
	var h := hero()
	if h == null or h.dead:
		e.stop()
		return
	if try_melee():
		return
	if e.attack_cd > float(e.def.get("attack_interval", 1.0)) - STRIKE_DELAY - 0.1:
		return # mid-swing
	e.walk_toward(h.global_position)
	e.velocity += separation() * 2.5
