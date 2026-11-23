class_name FlierBrain
extends EnemyBrain
## Hovers hover_height above the hero's feet, drifting side to side; every swoop_every s
## it stops, flashes for `telegraph` s, then dives along the line to where the hero was,
## and climbs back up.

enum Phase { HOVER, TELEGRAPH, SWOOP, CLIMB }

const SWOOP_SPEED := 520.0
const SWOOP_MAX_TIME := 0.9
const CLIMB_TIME := 0.7
const DRIFT := 200.0
const DRIFT_RATE := 0.9

var phase := Phase.HOVER
var _clock := randf() * TAU
var _cd := -1.0
var _t := 0.0
var _dive := Vector2.DOWN


func tick(enemy: Enemy, hero: Node2D, delta: float) -> void:
	if _cd < 0.0:
		_cd = float(enemy.def.get("swoop_every", 3.0)) * randf_range(0.6, 1.0)
	_clock += delta
	match phase:
		Phase.HOVER, Phase.CLIMB:
			_cd -= delta
			var hh := float(enemy.def.get("hover_height", 180.0))
			var goal := Vector2(hero.global_position.x + sin(_clock * DRIFT_RATE) * DRIFT,
					hero.global_position.y - hh)
			var v := (goal - enemy.global_position)
			var spd := enemy.speed
			enemy.velocity = enemy.velocity.lerp(v.limit_length(spd), minf(1.0, delta * 5.0))
			if v.length() < 24.0:
				enemy.velocity *= 0.8
			enemy.face_toward(hero.global_position.x)
			enemy.play("idle")
			if phase == Phase.CLIMB:
				_t -= delta
				if _t <= 0.0:
					phase = Phase.HOVER
			elif _cd <= 0.0:
				phase = Phase.TELEGRAPH
				_t = float(enemy.def.get("telegraph", 0.5))
				enemy.telegraph(_t)
		Phase.TELEGRAPH:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))
			enemy.face_toward(hero.global_position.x)
			_t -= delta
			if _t <= 0.0:
				var aim := hero.global_position + Vector2(0.0, -30.0) - enemy.global_position
				_dive = aim.normalized() if aim.length() > 1.0 else Vector2.DOWN
				phase = Phase.SWOOP
				_t = SWOOP_MAX_TIME
				enemy.play("swoop")
		Phase.SWOOP:
			enemy.velocity = _dive * SWOOP_SPEED
			if absf(_dive.x) > 0.05:
				enemy.face_dir(int(signf(_dive.x)))
			_t -= delta
			var low := enemy.global_position.y >= hero.global_position.y - 10.0
			if _t <= 0.0 or low:
				phase = Phase.CLIMB
				_t = CLIMB_TIME
				_cd = float(enemy.def.get("swoop_every", 3.0))
