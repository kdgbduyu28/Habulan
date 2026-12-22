class_name MiteLook
extends EnemyLook
## Burrow mite: a round, striped, six-legged pest with pincers and too many teeth for its size.

var _legs: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	_legs.clear()
	_sphere(0.36, color, Vector3(0, 0.42, 0.12), null, 0.62)
	_sphere(0.33, color.darkened(0.25), Vector3(0, 0.5, 0.3), null, 0.5)
	var head := _pivot("Head", Vector3(0, 0.42, -0.24))
	_sphere(0.24, color.lightened(0.15), Vector3.ZERO, head)
	for s: float in [-1.0, 1.0]:
		_eye(0.075, Color("#ffe08a"), Vector3(0.12 * s, 0.09, -0.18), head)
		_cone(0.05, 0.26, Color("#f0dfb4"), Vector3(0.11 * s, -0.08, -0.26), Vector3(-80.0, 0.0, -20.0 * s), head)
		_cylinder(0.02, 0.3, accent, Vector3(0.1 * s, 0.28, -0.08), Vector3(-25.0, 0.0, -20.0 * s), head)
		for i in 3:
			var leg := _pivot("Leg", Vector3(0.26 * s, 0.34, -0.1 + 0.2 * float(i)))
			_cylinder(0.035, 0.4, accent, Vector3(0.12 * s, -0.12, 0), Vector3(0, 0, 45.0 * s), leg)
			_legs.append(leg)


func _idle(t: float) -> void:
	_sway.position.y = 0.02 * absf(sin(t * 9.0))
	for i in _legs.size():
		_legs[i].rotation.y = 0.35 * sin(t * 14.0 + float(i) * 2.0)
