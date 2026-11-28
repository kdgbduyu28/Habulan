class_name AswangLook
extends EnemyLook
## The Aswang: a tall gaunt torso, long arms ending in claw cones, a hunched neck, a head under a
## stack of long dark hair planes, red eyes, and two bat-wing fans (quads on pivots) that fold
## against the back at rest and spread for the dive tell (spread()). Shadow doubles use it too.
## Look units: 1.1 tall (the Aswang's figure scales it to 2 m).

const CLAW := Color("#d8d0c0")
const FOLD_DEG := 70.0
const SPREAD_DEG := -10.0
const WING_TIME := 0.18

var wings: Array[Node3D] = []
var eye_color := Color("#ff2a2a")

var _spread := false
var _wing_tween: Tween = null


func _build(def: Dictionary) -> void:
	wings.clear()
	eye_color = Color.html(str(def.get("eye_color", "#ff2a2a")))
	var hair := color.darkened(0.6)
	# Thin legs and a tall, narrow torso.
	for side: float in [-1.0, 1.0]:
		_cylinder(0.035, 0.36, accent, Vector3(0.06 * side, 0.18, 0.0))
	_capsule(0.11, 0.5, color, Vector3(0.0, 0.58, 0.02), Vector3(-8.0, 0.0, 0.0))
	_box(Vector3(0.3, 0.08, 0.16), color.darkened(0.15), Vector3(0.0, 0.8, 0.03))  # bony shoulders
	# Hunched neck and the head pushed forward.
	_cylinder(0.04, 0.14, color, Vector3(0.0, 0.88, -0.04), Vector3(-40.0, 0.0, 0.0))
	var head := _pivot("Head", Vector3(0.0, 0.95, -0.1))
	_sphere(0.1, color.lightened(0.1), Vector3.ZERO, head, 0.22)
	for side: float in [-1.0, 1.0]:
		_eye(0.022, eye_color, Vector3(0.04 * side, 0.01, -0.09), head)
	# Long hair: a stack of dark planes hanging down the back and sides.
	for k in 4:
		var w := 0.26 - 0.03 * float(k)
		_box(Vector3(w, 0.42, 0.01), hair, Vector3(0.0, -0.12 - 0.02 * float(k), 0.05 + 0.025 * float(k)),
				Vector3(-6.0 - 3.0 * float(k), 0.0, 0.0), head)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.01, 0.34, 0.12), hair, Vector3(0.09 * side, -0.1, 0.0), Vector3(0.0, 0.0, 6.0 * side), head)
	# Long arms to the knees, claws at the ends.
	for side: float in [-1.0, 1.0]:
		var arm := _pivot("Arm%s" % ("R" if side > 0.0 else "L"), Vector3(0.15 * side, 0.8, 0.0))
		arm.rotation_degrees = Vector3(-10.0, 0.0, 8.0 * side)
		_cylinder(0.025, 0.5, color, Vector3(0.0, -0.25, 0.0), Vector3.ZERO, arm)
		for c in 3:
			_cone(0.015, 0.1, CLAW, Vector3(0.02 * float(c - 1), -0.54, -0.02), Vector3(-160.0, 0.0, 0.0), arm)
	# Wings: pivots at the shoulder blades, a fan of three quads each.
	for side: float in [-1.0, 1.0]:
		var pivot := _pivot("Wing%s" % ("R" if side > 0.0 else "L"), Vector3(0.08 * side, 0.78, 0.09))
		for f in 3:
			var ang := -25.0 + 25.0 * float(f)
			_box(Vector3(0.42, 0.26, 0.01), color.darkened(0.3 + 0.08 * float(f)),
					Vector3(0.22 * side, 0.05 - 0.07 * float(f), 0.0), Vector3(0.0, 0.0, ang * side), pivot)
		pivot.rotation_degrees = _wing_rot(side, false)
		wings.append(pivot)


## The wing pivot's rotation for a side: folded down against the back, or spread out.
func _wing_rot(side: float, spread_out: bool) -> Vector3:
	var z := SPREAD_DEG if spread_out else FOLD_DEG
	return Vector3(0.0, (-15.0 if spread_out else 25.0) * side, -z * side)


## Spreads the wings (dive tell) or folds them (rest).
func spread(on: bool) -> void:
	if on == _spread:
		return
	_spread = on
	if _wing_tween != null:
		_wing_tween.kill()
	if not is_inside_tree():
		for w in wings:
			w.rotation_degrees = _wing_rot(signf(w.position.x), on)
		return
	_wing_tween = create_tween().set_parallel(true)
	for w in wings:
		_wing_tween.tween_property(w, "rotation_degrees", _wing_rot(signf(w.position.x), on), WING_TIME)


func is_spread() -> bool:
	return _spread


func _idle(t: float) -> void:
	_sway.position.y = 0.025 * sin(t * 1.6)
	_sway.rotation.z = deg_to_rad(2.0) * sin(t * 0.8)
