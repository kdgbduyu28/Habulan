class_name Targeting
extends RefCounted
## Pure lock-on targeting rules.
## A candidate is a Dictionary {pos: Vector3, alive: bool, visible: bool, weak: bool,
## object: bool}. `object` marks puzzle objects (switches): they are considered only when no
## valid non-object candidate exists (an enemy anywhere in the cone and range beats a switch).
## `visible` is precomputed by the caller (LockOn: not occluded at pick time).
##
## Yaw convention matches CameraRig: yaw 0 looks toward -Z, so a hero facing yaw `a` has
## forward (-sin a, 0, -cos a).
##
## CYCLE ORDER: with cam_right the camera's right vector and
## cam_forward = Vector3.UP.cross(cam_right) (right = +X gives forward = -Z), a candidate's
## screen angle is atan2(dot(dir, cam_right), dot(dir, cam_forward)) on the XZ plane, so
## left < centre < right. "Clockwise" = increasing angle, wrapping to the smallest.

const MAX_DIST := 15.0
const BREAK_DIST := 20.0
const CONE_DEG := 70.0
const OCCLUDED_BREAK := 1.5
const WEAK_BONUS := 0.5


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


static func _valid(c: Dictionary) -> bool:
	return bool(c.get("alive", false)) and bool(c.get("visible", false))


## Index of the best candidate in front of the hero, or -1.
static func pick(hero_pos: Vector3, fwd: Vector3, cands: Array) -> int:
	var f := _flat(fwd)
	if f.length_squared() < 0.000001:
		return -1
	f = f.normalized()
	var best := _pick_among(hero_pos, f, cands, false)
	if best == -1:
		best = _pick_among(hero_pos, f, cands, true)
	return best


static func _pick_among(hero_pos: Vector3, f: Vector3, cands: Array, objects: bool) -> int:
	var best := -1
	var best_score := INF
	for i in cands.size():
		var c: Dictionary = cands[i]
		if not _valid(c) or bool(c.get("object", false)) != objects:
			continue
		var d: Vector3 = (c["pos"] as Vector3) - hero_pos
		var dist := d.length()
		if dist > MAX_DIST:
			continue
		var fd := _flat(d)
		var angle := 0.0
		if fd.length_squared() > 0.000001:
			angle = rad_to_deg(f.angle_to(fd.normalized()))
		if angle > CONE_DEG:
			continue
		var score := angle / CONE_DEG + dist / MAX_DIST
		if bool(c.get("weak", false)):
			score -= WEAK_BONUS
		if score < best_score:
			best_score = score
			best = i
	return best


static func screen_angle(hero_pos: Vector3, cam_right: Vector3, pos: Vector3) -> float:
	var right := _flat(cam_right).normalized()
	var fwd := Vector3.UP.cross(right)
	var d := _flat(pos - hero_pos)
	return atan2(d.dot(right), d.dot(fwd))


## Next valid candidate with a larger screen angle than `current`, wrapping to the smallest.
## Returns `current` when there is no other valid candidate.
static func cycle(hero_pos: Vector3, cam_right: Vector3, cands: Array, current: int) -> int:
	var cur_angle := -INF
	if current >= 0 and current < cands.size():
		cur_angle = screen_angle(hero_pos, cam_right, (cands[current] as Dictionary)["pos"])
	var skip_objects := false
	for i in cands.size():
		var o: Dictionary = cands[i]
		if _valid(o) and not bool(o.get("object", false)) \
				and ((o["pos"] as Vector3) - hero_pos).length() <= MAX_DIST:
			skip_objects = true
			break
	var next := -1
	var next_angle := INF
	var first := -1
	var first_angle := INF
	for i in cands.size():
		if i == current:
			continue
		var c: Dictionary = cands[i]
		if not _valid(c) or ((c["pos"] as Vector3) - hero_pos).length() > MAX_DIST:
			continue
		if skip_objects and bool(c.get("object", false)):
			continue
		var a := screen_angle(hero_pos, cam_right, c["pos"])
		if a < first_angle:
			first_angle = a
			first = i
		if a > cur_angle and a < next_angle:
			next_angle = a
			next = i
	if next != -1:
		return next
	if first != -1:
		return first
	return current


static func should_break(dist: float, alive: bool, occluded_for: float) -> bool:
	return dist > BREAK_DIST or not alive or occluded_for > OCCLUDED_BREAK
