class_name HeroMotion
extends RefCounted
## Pure movement math for the hero: camera-relative direction, speed bands, ledge test, yaw turning.


## `input.y < 0` is forward. Result lies on the XZ plane with length min(input.length(), 1).
static func camera_relative(input: Vector2, cam_yaw: float) -> Vector3:
	var v := input.limit_length(1.0)
	return Vector3(v.x, 0.0, v.y).rotated(Vector3.UP, cam_yaw)


## 0 below 0.15, `walk` up to 0.6, `run` above.
static func speed_for(input_len: float, walk: float, run: float) -> float:
	if input_len < 0.15:
		return 0.0
	if input_len <= 0.6:
		return walk
	return run


## A ledge is climbable when its top is more than 0.4 and at most 1.3 above the feet.
static func ledge_climbable(foot_y: float, ledge_top_y: float) -> bool:
	var dh := ledge_top_y - foot_y
	return dh > 0.4 and dh <= 1.3


## Moves cur_yaw toward target_yaw by at most max_step along the shortest arc; never overshoots.
static func turn_toward(cur_yaw: float, target_yaw: float, max_step: float) -> float:
	var diff := wrapf(target_yaw - cur_yaw, -PI, PI)
	if absf(diff) <= max_step:
		return target_yaw
	return wrapf(cur_yaw + signf(diff) * max_step, -PI, PI)


## Dodge speed as a multiple of its average, `p` 0..1 through it: a fast start that eases out over
## the same distance (the curve's mean is 1).
static func dodge_curve(p: float) -> float:
	return 1.6 - 1.2 * clampf(p, 0.0, 1.0)
