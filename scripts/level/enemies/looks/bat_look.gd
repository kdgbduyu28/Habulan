class_name BatLook
extends EnemyLook
## Shadow bat: a round body and head, pointed ears, red eyes, and two wing quads on pivots that
## flap with a sine at FLAP_HZ.

const FLAP_HZ := 8.0
const FLAP_DEG := 35.0
const EYES := Color("#ff3030")

var wings: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	wings.clear()
	_sphere(0.3, color, Vector3(0.0, 0.5, 0.0))
	var head := _pivot("Head", Vector3(0.0, 0.78, -0.12))
	_sphere(0.2, color.lightened(0.1), Vector3.ZERO, head)
	for side: float in [-1.0, 1.0]:
		_cone(0.07, 0.2, accent, Vector3(0.11 * side, 0.2, 0.0), Vector3(0.0, 0.0, -15.0 * side), head)
		_eye(0.045, EYES, Vector3(0.08 * side, 0.02, -0.17), head)
		var pivot := _pivot("Wing%s" % ("R" if side > 0.0 else "L"), Vector3(0.24 * side, 0.55, 0.0))
		_box(Vector3(0.75, 0.02, 0.42), color.darkened(0.25), Vector3(0.4 * side, 0.0, 0.05), Vector3.ZERO, pivot)
		_box(Vector3(0.4, 0.02, 0.26), accent, Vector3(0.82 * side, -0.04, 0.12), Vector3(0.0, 0.0, -10.0 * side), pivot)
		wings.append(pivot)


func _idle(t: float) -> void:
	_sway.position.y = 0.05 * sin(t * FLAP_HZ * TAU)
	var flap := deg_to_rad(FLAP_DEG) * sin(t * FLAP_HZ * TAU)
	for w in wings:
		w.rotation.z = flap * (1.0 if w.position.x > 0.0 else -1.0)
