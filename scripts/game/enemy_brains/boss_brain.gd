class_name BossBrain
extends Brain
## Shared boss loop: chase + melee between special attacks picked in rotation.

const TELEGRAPH_TIME := 0.8

var specials: Array = [] # method names, in rotation
var special_cd := 3.0
var special_interval := 5.0
var _busy := 0.0
var _next := 0
var _enraged := false


func physics(delta: float) -> void:
	var h := hero()
	if h == null or h.dead:
		e.stop()
		return
	_busy = maxf(_busy - delta, 0.0)
	special_cd = maxf(special_cd - delta, 0.0)
	if not _enraged and e.hp <= e.max_hp * enrage_at():
		_enraged = true
		on_enrage()
	if _busy > 0.0:
		busy_physics(delta)
		return
	if special_cd <= 0.0 and not specials.is_empty():
		special_cd = special_interval * (0.75 if _enraged else 1.0)
		var m: String = specials[_next % specials.size()]
		_next += 1
		call(m)
		return
	if try_melee():
		return
	if e.attack_cd > float(e.def.get("attack_interval", 1.4)) - STRIKE_DELAY - 0.1:
		return
	e.walk_toward(h.global_position, speed_mult())


## Fraction of HP at which the boss enrages.
func enrage_at() -> float:
	return 0.5


func on_enrage() -> void:
	pass


func speed_mult() -> float:
	return 1.0


func busy_physics(_delta: float) -> void:
	e.stop()


func busy(t: float) -> void:
	_busy = maxf(_busy, t)


## Telegraph a circle, then hit the hero if they're still inside it.
func slam_at(at: Vector3, radius: float, mult: float, anim := "") -> void:
	busy(TELEGRAPH_TIME + 0.3)
	e.stop()
	if anim != "" and e.anim != null:
		e.anim.full(anim)
	Telegraph.spawn(e.get_parent(), at, radius, TELEGRAPH_TIME, func():
		if not is_instance_valid(e) or e.dead:
			return
		Fx.ring(e.get_parent(), at, radius, Color(1, 0.4, 0.3, 0.8), 0.3)
		var h := hero()
		if h != null and Vector2(h.global_position.x - at.x, h.global_position.z - at.z).length() <= radius:
			e.strike(mult)
		var cam := h.camera() if h != null else null
		if cam != null:
			cam.shake(0.22, 0.25))
