class_name ShadeLook
extends EnemyLook
## Mist shade: a hooded shroud that frays into strips, with two pale eyes and thin reaching arms.

var _strips: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	var pale := color.lightened(0.25)
	_cone(0.34, 0.85, color, Vector3(0, 0.55, 0))
	_sphere(0.21, color.lightened(0.1), Vector3(0, 0.94, 0), null, 0.46)
	_sphere(0.15, Color("#1d2a3c"), Vector3(0, 0.92, -0.09))
	for s: float in [-1.0, 1.0]:
		_eye(0.035, Color("#e8fbff"), Vector3(s * 0.065, 0.95, -0.23))
		_capsule(0.05, 0.42, pale, Vector3(s * 0.27, 0.66, -0.2), Vector3(62, s * 14.0, 0))
	for i in 6:
		var a := TAU * float(i) / 6.0
		var p := _pivot("Strip%d" % i, Vector3(cos(a) * 0.24, 0.32, sin(a) * 0.24))
		_box(Vector3(0.12, 0.34, 0.04), color if i % 2 else pale, Vector3(0, -0.13, 0), Vector3(0, -rad_to_deg(a) + 90.0, 0), p)
		_strips.append(p)


func _idle(t: float) -> void:
	_sway.position.y = 0.06 + 0.05 * sin(t * 2.1)
	_sway.rotation.z = 0.06 * sin(t * 1.3)
	for i in _strips.size():
		_strips[i].rotation.x = 0.35 * sin(t * 2.6 + float(i))
