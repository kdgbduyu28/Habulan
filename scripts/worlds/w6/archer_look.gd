class_name ArcherLook
extends EnemyLook
## Void archer: a hood with nothing in it but two lights, a robe that ends in tatters, and a bow of
## bent dark that opens as it draws.

const LIGHT := Color("#ff6adf")

var drawn := false

var _bow: Node3D = null
var _hand: Node3D = null
var _tails: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	_tails.clear()
	_cone(0.34, 0.85, color, Vector3(0, 0.52, 0))
	_capsule(0.17, 0.4, color.lightened(0.05), Vector3(0, 0.66, 0))
	for i in 6:
		var a := TAU * float(i) / 6.0
		var p := _pivot("Tail", Vector3(sin(a) * 0.2, 0.2, cos(a) * 0.2))
		_cone(0.09, 0.36, color.darkened(0.15 * float(i % 2)), Vector3(0, -0.12, 0), Vector3(180, 0, 0), p)
		_tails.append(p)
	_sphere(0.2, color.darkened(0.1), Vector3(0, 0.94, 0.02))
	_cone(0.17, 0.36, color.darkened(0.1), Vector3(0, 1.06, 0.1), Vector3(38, 0, 0))
	_sphere(0.145, Color("#08040c"), Vector3(0, 0.92, -0.08))
	for s: float in [-1.0, 1.0]:
		_eye(0.034, LIGHT, Vector3(0.055 * s, 0.94, -0.215))
	_bow = _pivot("Bow", Vector3(-0.2, 0.68, -0.36))
	for s: float in [-1.0, 1.0]:
		_capsule(0.03, 0.4, Color("#6a3f8c"), Vector3(0, 0.17 * s, 0.03), Vector3(18.0 * s, 0, 0), _bow)
		_cone(0.03, 0.2, LIGHT, Vector3(0, 0.42 * s, 0.13), Vector3(40.0 * s + (180.0 if s < 0 else 0.0), 0, 0), _bow)
	_capsule(0.05, 0.4, color, Vector3(-0.2, 0.7, -0.18), Vector3(80, 0, 0))
	_hand = _pivot("Hand", Vector3(0.12, 0.7, -0.24))
	_capsule(0.045, 0.32, color, Vector3(0.06, 0, 0.14), Vector3(80, -20, 0), _hand)
	_sphere(0.05, LIGHT.darkened(0.3), Vector3.ZERO, _hand)


func _idle(t: float) -> void:
	_sway.position.y = 0.04 * sin(t * 2.2)
	for i in _tails.size():
		_tails[i].rotation_degrees.x = 14.0 * sin(t * 2.6 + float(i) * 1.3)
	_hand.position.z = lerpf(_hand.position.z, 0.02 if drawn else -0.24, 0.12)
	_bow.scale.z = lerpf(_bow.scale.z, 1.9 if drawn else 1.0, 0.12)
