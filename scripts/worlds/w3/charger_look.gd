class_name ChargerLook
extends BruteLook
## Horned charger: a tamaraw of the high grass with slabs of rock grown over its back and two
## straight swept horns.

var _legs: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	_arms.clear()
	_legs.clear()
	_capsule(0.32, 1.05, color, Vector3(0, 0.6, 0.1), Vector3(-90, 0, 0))
	for i in 3:
		_box(Vector3(0.5 - 0.06 * float(i), 0.14, 0.3), Color("#8d8a86").darkened(0.08 * float(i % 2)), Vector3(0, 0.92 - 0.02 * float(i), -0.16 + 0.27 * float(i)), Vector3(8, 0, 4.0 * float(i % 2)))
	var head := _pivot("Head", Vector3(0, 0.62, -0.5))
	_sphere(0.22, color.lightened(0.06), Vector3(0, 0, -0.06), head, 0.38)
	_box(Vector3(0.24, 0.17, 0.2), color.lightened(0.2), Vector3(0, -0.09, -0.23), Vector3.ZERO, head)
	for s: float in [-1.0, 1.0]:
		_eye(0.032, Color("#ff9a3a"), Vector3(0.13 * s, 0.06, -0.2), head)
		_cone(0.06, 0.46, Color("#efe2c4"), Vector3(0.17 * s, 0.28, 0.0), Vector3(16, 0, -26.0 * s), head)
		_cone(0.05, 0.16, color, Vector3(0.25 * s, 0.05, 0.02), Vector3(0, 0, -95.0 * s), head)
		for z: float in [-0.26, 0.42]:
			var leg := _pivot("Leg", Vector3(0.2 * s, 0.42, z))
			_capsule(0.085, 0.42, color.darkened(0.1), Vector3(0, -0.18, 0), Vector3.ZERO, leg)
			_cylinder(0.09, 0.08, accent, Vector3(0, -0.38, 0), Vector3.ZERO, leg)
			_legs.append(leg)
	_arms.append(head)


## Head down for the rush.
func rear(on: bool) -> void:
	for a in _arms:
		a.rotation_degrees.x = -32.0 if on else 0.0


func _idle(t: float) -> void:
	_sway.position.y = 0.02 * absf(sin(t * 6.0))
	for i in _legs.size():
		_legs[i].rotation_degrees.x = 22.0 * sin(t * 9.0 + PI * float(i % 2))
