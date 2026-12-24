class_name MaskLook
extends EnemyLook
## Bark mask: a big carved face walking on bent roots, leaves for hair, eyes lit from inside.

var face: Node3D = null
var _legs: Array[Node3D] = []
var _tilt := 0.0


func _build(_def: Dictionary) -> void:
	_legs.clear()
	face = _pivot("Face", Vector3(0, 0.62, 0))
	_sphere(0.36, color, Vector3(0, 0.04, 0.03), face, 0.92)
	_box(Vector3(0.6, 0.12, 0.16), color.darkened(0.3), Vector3(0, 0.2, -0.27), Vector3(8, 0, 0), face)
	_box(Vector3(0.1, 0.26, 0.16), color.lightened(0.18), Vector3(0, 0.03, -0.36), Vector3(-8, 0, 0), face)
	_box(Vector3(0.36, 0.1, 0.1), Color("#2a1c16"), Vector3(0, -0.2, -0.31), Vector3.ZERO, face)
	for s: float in [-1.0, 1.0]:
		_eye(0.07, Color("#ffb03a"), Vector3(0.16 * s, 0.09, -0.32), face)
		_cone(0.035, 0.12, Color("#efe0c0"), Vector3(0.1 * s, -0.16, -0.35), Vector3(180, 0, 0), face)
		_box(Vector3(0.09, 0.34, 0.05), accent, Vector3(0.29 * s, -0.04, -0.2), Vector3(0, -38.0 * s, 0), face)
		var leg := _pivot("Leg", Vector3(0.16 * s, 0.3, 0.02))
		_capsule(0.05, 0.3, color.darkened(0.25), Vector3(0.06 * s, -0.08, 0), Vector3(0, 0, 28.0 * s), leg)
		_capsule(0.045, 0.24, color.darkened(0.35), Vector3(0.08 * s, -0.2, -0.03), Vector3(0, 0, -14.0 * s), leg)
		_legs.append(leg)
	for i in 5:
		_cone(0.07, 0.34, Color("#6a9a42").darkened(0.12 * float(i % 2)), Vector3(-0.2 + 0.1 * float(i), 0.5, 0.05), Vector3(24, 0, 30.0 - 15.0 * float(i)), face)


## Half a mask: narrower, with a raw edge.
func halve() -> void:
	face.scale = Vector3(0.7, 1.0, 1.0)
	_box(Vector3(0.05, 0.8, 0.5), Color("#d8a868"), Vector3(0.3, 0.04, 0.0), Vector3.ZERO, face)


func pose(p: String) -> void:
	_tilt = {"windup": 0.55, "attack": -0.9, "recover": -0.35, "stagger": 0.8}.get(p, 0.0)


func _idle(t: float) -> void:
	face.rotation.x = lerp_angle(face.rotation.x, _tilt, 0.25)
	face.rotation.z = 0.09 * sin(t * 7.0)
	for i in _legs.size():
		_legs[i].rotation.x = 0.55 * sin(t * 11.0 + PI * float(i))
