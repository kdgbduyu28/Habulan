extends Brain
## Aswang: fast and direct, with a short lunge when close.

const LUNGE_RANGE := 4.0
const LUNGE_TIME := 0.25
const LUNGE_COOLDOWN := 3.5

var _lunge_cd := 1.5
var _lunging := 0.0
var _lunge_dir := Vector3.ZERO
var _aggro := false
var _wander_to := Vector3.INF

const AGGRO_RANGE := 9.0
const LEASH := 22.0


## Field aswang only chase when you come close, and give up far from home.
## Returns true while idling (no chase this frame).
func _idle_wander(_delta: float) -> bool:
	var home: Vector3 = e.get_meta("home", e.global_position)
	var d := e.distance_to_hero()
	if _aggro and (d > AGGRO_RANGE * 2.0 or e.global_position.distance_to(home) > LEASH):
		_aggro = false
	elif not _aggro and d <= AGGRO_RANGE:
		_aggro = true
	if _aggro:
		return false
	if _wander_to == Vector3.INF or e.global_position.distance_to(_wander_to) < 1.0:
		_wander_to = home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	e.walk_toward(_wander_to, 0.35)
	return true


func physics(delta: float) -> void:
	var h := hero()
	if h == null or h.dead:
		e.stop()
		return
	_lunge_cd = maxf(_lunge_cd - delta, 0.0)
	if e.source == "ambient" and _idle_wander(delta):
		return
	if _lunging > 0.0:
		_lunging -= delta
		e.velocity = _lunge_dir * e.speed * 2.6
		if _lunging <= 0.0:
			try_melee(1.2)
		return
	if try_melee():
		return
	if e.attack_cd > float(e.def.get("attack_interval", 1.0)) - STRIKE_DELAY - 0.1:
		return
	var d := e.distance_to_hero()
	if d < LUNGE_RANGE and d > 1.8 and _lunge_cd <= 0.0 and e.root_time <= 0.0:
		_lunge_cd = LUNGE_COOLDOWN
		_lunging = LUNGE_TIME
		_lunge_dir = (h.global_position - e.global_position).normalized()
		_lunge_dir.y = 0.0
		e.face(h.global_position)
		return
	e.walk_toward(h.global_position)
	e.velocity += separation(1.3) * 2.0
