class_name BruteLook
extends EnemyLook
## Tunnel brute: a blind, slab-shouldered digger with spade claws, stone plates and tusks.

var _arms: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	_arms.clear()
	_capsule(0.4, 0.9, color, Vector3(0, 0.55, 0.08), Vector3(-35, 0, 0))
	_sphere(0.34, color.darkened(0.12), Vector3(0, 0.4, 0.38), null, 0.6)
	for i in 4:
		_box(Vector3(0.52 - 0.06 * float(i), 0.12, 0.26), Color("#7c7c86").darkened(0.06 * float(i % 2)),
				Vector3(0, 0.98 - 0.1 * float(i), -0.1 + 0.2 * float(i)), Vector3(18, 0, 4.0 * float(i % 2)))
	var head := _pivot("Head", Vector3(0, 0.62, -0.42))
	_sphere(0.26, color.lightened(0.08), Vector3.ZERO, head, 0.46)
	_cone(0.12, 0.26, Color("#e8a0a0"), Vector3(0, -0.02, -0.28), Vector3(-90, 0, 0), head)
	for s: float in [-1.0, 1.0]:
		_eye(0.03, Color("#ff5a3a"), Vector3(0.12 * s, 0.1, -0.2), head)
		_cone(0.045, 0.24, Color("#f0dfb4"), Vector3(0.14 * s, -0.12, -0.22), Vector3(-30, 0, 18.0 * s), head)
		_cylinder(0.1, 0.24, accent, Vector3(0.2 * s, 0.12, 0.3))
		var arm := _pivot("Arm", Vector3(0.42 * s, 0.62, -0.14))
		_capsule(0.13, 0.5, color.darkened(0.08), Vector3(0.04 * s, -0.2, -0.06), Vector3(20, 0, 8.0 * s), arm)
		for i in 3:
			_cone(0.05, 0.28, Color("#d8d0c0"), Vector3((0.04 + 0.08 * float(i - 1)) * s, -0.44, -0.24), Vector3(-110, 0, 0), arm)
		_arms.append(arm)


## Claws up for the charge.
func rear(on: bool) -> void:
	for a in _arms:
		a.rotation_degrees.x = -75.0 if on else 0.0


func _idle(t: float) -> void:
	_sway.position.y = 0.02 * sin(t * 2.2)
	_sway.rotation.z = deg_to_rad(3.0) * sin(t * 1.3)
