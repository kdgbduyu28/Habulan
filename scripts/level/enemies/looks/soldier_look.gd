class_name SoldierLook
extends EnemyLook
## Tin soldier: a wind-up toy guard, stiff legs, tall hat, a turning key in its back.

var _key: Node3D = null


func _build(_def: Dictionary) -> void:
	var tin := Color("#aeb6c0")
	var brass := Color("#d8a94c")
	for s: float in [-1.0, 1.0]:
		_cylinder(0.08, 0.36, Color("#2a3350"), Vector3(0.12 * s, 0.18, 0))
		_box(Vector3(0.14, 0.08, 0.24), Color("#1a1a20"), Vector3(0.12 * s, 0.04, -0.04))
		_cylinder(0.055, 0.38, color.darkened(0.1), Vector3(0.28 * s, 0.56, -0.02), Vector3(-15.0, 0, 6.0 * s))
	_cylinder(0.22, 0.42, color, Vector3(0, 0.56, 0))
	_box(Vector3(0.08, 0.4, 0.02), brass, Vector3(0, 0.56, -0.22))
	_box(Vector3(0.46, 0.06, 0.3), brass, Vector3(0, 0.76, 0))
	_sphere(0.17, tin, Vector3(0, 0.92, 0))
	_cylinder(0.17, 0.3, Color("#22242e"), Vector3(0, 1.14, 0))
	_box(Vector3(0.12, 0.1, 0.03), brass, Vector3(0, 1.12, -0.17))
	for s: float in [-1.0, 1.0]:
		_eye(0.035, Color("#ff7a30"), Vector3(0.07 * s, 0.95, -0.15))
	_cylinder(0.025, 1.0, Color("#8a6442"), Vector3(0.32, 0.6, -0.16), Vector3(-10, 0, 0))
	_cone(0.06, 0.2, tin, Vector3(0.32, 1.18, -0.27), Vector3(-10, 0, 0))
	_key = _pivot("Key", Vector3(0, 0.58, 0.28))
	_cylinder(0.03, 0.14, brass, Vector3.ZERO, Vector3(90, 0, 0), _key)
	_box(Vector3(0.3, 0.12, 0.04), brass, Vector3(0, 0, 0.09), Vector3.ZERO, _key)


func _idle(t: float) -> void:
	_sway.rotation.z = deg_to_rad(5.0) * signf(sin(t * 5.0))
	if _key != null:
		_key.rotation.z = t * 3.0
