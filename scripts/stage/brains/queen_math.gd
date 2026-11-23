class_name QueenMath
extends RefCounted
## Pure helpers for the Aswang Queen (see tests/unit/test_queen_math.gd).

## 1 above half hp, 2 at or below it.
static func phase_for(hp: int, max_hp: int) -> int:
	return 2 if max_hp > 0 and hp * 2 <= max_hp else 1


## Multiplier applied to every wait time in `phase` (phase 2 = timer_mult, e.g. 0.8 = 25% faster).
static func timer_scale(phase: int, timer_mult: float) -> float:
	return timer_mult if phase >= 2 else 1.0


## Multiplier for speeds in `phase` (the inverse: timers x0.8 means speeds x1.25).
static func speed_scale(phase: int, timer_mult: float) -> float:
	return 1.0 / maxf(timer_mult, 0.1) if phase >= 2 else 1.0


## Evenly fanned shot angles centred on `base` (radians), `n` shots `spread` apart.
static func fan_angles(base: float, n: int, spread: float) -> Array[float]:
	var out: Array[float] = []
	for i in n:
		out.append(base + (float(i) - float(n - 1) * 0.5) * spread)
	return out


## Unit direction of a dive from `from` towards `to` (straight down if they coincide).
static func dive_dir(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	return d.normalized() if d.length() > 1.0 else Vector2.DOWN
