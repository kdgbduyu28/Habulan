class_name QueenBrain
extends EnemyBrain
## The Aswang Queen. Phase 1 (> 50% hp): hovers in the top third, drifting over the hero;
## every dive_every s a telegraphed (dive_telegraph s) dive along a line to the hero then a
## low sweep across the screen; a 5-shot spit fan every spit_every s; summons bats every
## summon_every s. At 50% a `roar` s invulnerable roar while she turns red, then phase 2:
## every wait x phase2_timer_mult, speeds scaled to match, a Shriek wave each way at every
## dive landing, and crawlers instead of bats. Attack bodies live in QueenAttacks.

enum S { HOVER, CAST, DIVE_TELE, DIVE, SWEEP, RETURN, ROAR }

const CAST_TELE := 0.4
const SWEEP_TIME := 0.8
const SWEEP_SPEED := 560.0
const MAX_BROOD := 8
const DIVE_FLOOR_ABOVE := 100.0  # body centre this far above the ground at the bottom of a dive
const EDGE_PAD := 130.0

var state := S.HOVER
var phase := 1

var _t := 0.0
var _clock := 0.0
var _spit_cd := 2.0
var _summon_cd := 3.5
var _dive_cd := 4.5
var _cast := ""
var _dir := Vector2.DOWN
var _sweep_dir := 1.0
var _line: Line2D
var _brood: Array = []


func tick(enemy: Enemy, hero: Node2D, delta: float) -> void:
	_clock += delta
	var want := QueenMath.phase_for(enemy.hp, enemy.max_hp)
	if want > phase and state != S.ROAR:
		_begin_roar(enemy)
	match state:
		S.HOVER:
			_hover(enemy, hero, delta)
			_spit_cd -= delta
			_summon_cd -= delta
			_dive_cd -= delta
			_pick_attack(enemy, hero)
		S.CAST:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
			enemy.face_toward(hero.global_position.x)
			_t -= delta
			if _t <= 0.0:
				if _cast == "spit":
					QueenAttacks.spit_fan(enemy, hero)
				else:
					_brood.append_array(QueenAttacks.summon(enemy, phase, enemy.camera))
				state = S.HOVER
		S.DIVE_TELE:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))
			enemy.face_toward(hero.global_position.x)
			_t -= delta
			if _t <= 0.0:
				_free_line()
				state = S.DIVE
				enemy.play("swoop")
		S.DIVE:
			_dive(enemy, delta)
		S.SWEEP:
			enemy.velocity = Vector2(_sweep_dir * SWEEP_SPEED * _spd(enemy), 0.0)
			_t -= delta
			if _t <= 0.0 or _past_edge(enemy):
				state = S.RETURN
				_t = 0.9
		S.RETURN:
			_hover(enemy, hero, delta)
			_t -= delta
			if _t <= 0.0:
				state = S.HOVER
		S.ROAR:
			enemy.velocity = Vector2.ZERO
			_t -= delta
			if _t <= 0.0:
				enemy.invulnerable = false
				state = S.HOVER


func _ts(enemy: Enemy) -> float:
	return QueenMath.timer_scale(phase, float(enemy.def.get("phase2_timer_mult", 0.8)))


func _spd(enemy: Enemy) -> float:
	return QueenMath.speed_scale(phase, float(enemy.def.get("phase2_timer_mult", 0.8)))


func _hover(enemy: Enemy, hero: Node2D, delta: float) -> void:
	var x := hero.global_position.x + sin(_clock * 0.8) * 260.0
	var goal := Vector2(_clamp_x(enemy, x), float(enemy.def.get("hover_y", 190.0)))
	var v := goal - enemy.global_position
	enemy.velocity = enemy.velocity.lerp(v.limit_length(enemy.speed * _spd(enemy)), minf(1.0, delta * 4.0))
	enemy.face_toward(hero.global_position.x)
	enemy.play("idle")


func _clamp_x(enemy: Enemy, x: float) -> float:
	if enemy.camera == null:
		return x
	var half := enemy.get_viewport_rect().size.x * 0.5
	var cx := enemy.camera.global_position.x
	return clampf(x, cx - half + EDGE_PAD, cx + half - EDGE_PAD)


func _pick_attack(enemy: Enemy, hero: Node2D) -> void:
	if _dive_cd <= 0.0:
		_dive_cd = float(enemy.def.get("dive_every", 5.5)) * _ts(enemy)
		_begin_dive(enemy, hero)
	elif _spit_cd <= 0.0:
		_spit_cd = float(enemy.def.get("spit_every", 3.0)) * _ts(enemy)
		_begin_cast("spit", enemy)
	elif _summon_cd <= 0.0 and _brood_alive() < MAX_BROOD:
		_summon_cd = float(enemy.def.get("summon_every", 8.0)) * _ts(enemy)
		_begin_cast("summon", enemy)


func _begin_cast(kind: String, enemy: Enemy) -> void:
	_cast = kind
	_t = CAST_TELE * _ts(enemy)
	state = S.CAST
	enemy.telegraph(_t)


func _begin_dive(enemy: Enemy, hero: Node2D) -> void:
	var floor_y := _dive_floor(enemy, hero)
	var target := Vector2(hero.global_position.x, floor_y)
	_dir = QueenMath.dive_dir(enemy.global_position, target)
	_sweep_dir = 1.0 if _dir.x >= 0.0 else -1.0
	_t = float(enemy.def.get("dive_telegraph", 0.7)) * _ts(enemy)
	state = S.DIVE_TELE
	enemy.telegraph(_t)
	_free_line()
	_line = QueenAttacks.telegraph_line(enemy.get_parent(), enemy.global_position, _dir,
		(target - enemy.global_position).length() + 400.0)


func _dive_floor(enemy: Enemy, hero: Node2D) -> float:
	var top := enemy.layout.ground_top(hero.global_position.x) if enemy.layout != null else INF
	if top == INF:
		top = hero.global_position.y
	return top - DIVE_FLOOR_ABOVE


func _dive(enemy: Enemy, hero: Node2D) -> void:
	enemy.velocity = _dir * float(enemy.def.get("dive_speed", 760.0)) * _spd(enemy)
	if absf(_dir.x) > 0.05:
		enemy.face_dir(int(signf(_dir.x)))
	if enemy.global_position.y >= _dive_floor(enemy, hero) or enemy.global_position.y > 700.0:
		if phase >= 2:
			QueenAttacks.shriek(enemy, enemy.global_position.x, enemy.camera)
		state = S.SWEEP
		_t = SWEEP_TIME
		enemy.velocity.y = 0.0


func _past_edge(enemy: Enemy) -> bool:
	if enemy.camera == null:
		return false
	var half := enemy.get_viewport_rect().size.x * 0.5
	return absf(enemy.global_position.x - enemy.camera.global_position.x) > half - 60.0 \
			and signf(enemy.global_position.x - enemy.camera.global_position.x) == _sweep_dir


func _begin_roar(enemy: Enemy) -> void:
	phase = 2
	state = S.ROAR
	_free_line()
	enemy.invulnerable = true
	_t = float(enemy.def.get("roar", 1.2))
	enemy.telegraph(_t)
	enemy.velocity = Vector2.ZERO
	enemy.play("idle")
	var to := Db.hex_color(str(enemy.def.get("phase2_tint", "#ff4a4a")))
	var from := Db.hex_color(str(enemy.def.get("tint", "#ffffff")))
	var tw := enemy.create_tween()
	tw.tween_method(func(c: Color): enemy.rig.tint(c), from, to, _t)
	Audio.sfx("death")
	# Restart the clocks at phase-2 pace.
	_spit_cd = 1.5 * _ts(enemy)
	_summon_cd = 2.5 * _ts(enemy)
	_dive_cd = 3.0 * _ts(enemy)


func _brood_alive() -> int:
	var live: Array = []
	for b in _brood:
		if is_instance_valid(b) and not b.dead:
			live.append(b)
	_brood = live
	return _brood.size()


func _free_line() -> void:
	if _line != null and is_instance_valid(_line):
		_line.queue_free()
	_line = null


func _exit_tree() -> void:
	_free_line()
