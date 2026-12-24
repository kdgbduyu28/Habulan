class_name DrownedLook
extends EnemyLook
## Drowned husk: a broad figure of river mud and old boards, a torn fishing net over one shoulder,
## snails, water weed for hair and heavy fists.

var _arms: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	var weed := Color("#4f9a6a")
	_capsule(0.3, 0.72, color, Vector3(0, 0.52, 0))
	_sphere(0.2, color.lightened(0.08), Vector3(0, 0.95, -0.05))
	for s: float in [-1.0, 1.0]:
		_eye(0.045, Color("#ffe08a"), Vector3(s * 0.085, 0.97, -0.23))
		_capsule(0.11, 0.3, accent.lightened(0.15), Vector3(s * 0.16, 0.14, 0))
		var arm := _pivot("Arm", Vector3(s * 0.34, 0.74, 0))
		_capsule(0.1, 0.5, color, Vector3(s * 0.05, -0.22, -0.06), Vector3(14, 0, s * 8.0), arm)
		_sphere(0.15, color.darkened(0.15), Vector3(s * 0.08, -0.46, -0.12), arm)
		_arms.append(arm)
	for i in 5:
		var a := TAU * float(i) / 5.0
		_box(Vector3(0.05, 0.3, 0.03), weed.darkened(0.12 * float(i % 2)), Vector3(cos(a) * 0.15, 1.0, sin(a) * 0.13 + 0.04), Vector3(10.0 * sin(a), 0, -14.0 * cos(a)))
	for i in 3:  # boards nailed across the chest
		_box(Vector3(0.46 - 0.06 * i, 0.09, 0.05), Color("#7a5a40").darkened(0.1 * i), Vector3(0, 0.72 - 0.15 * i, -0.28), Vector3(0, 0, 7.0 - 7.0 * i))
	for i in 4:  # the net
		_box(Vector3(0.03, 0.62, 0.02), Color("#d8c8a0"), Vector3(-0.2 + 0.11 * i, 0.62, 0.3), Vector3(0, 0, 32))
		_box(Vector3(0.03, 0.62, 0.02), Color("#d8c8a0"), Vector3(-0.2 + 0.11 * i, 0.62, 0.3), Vector3(0, 0, -32))
	_sphere(0.06, Color("#e0905a"), Vector3(0.24, 0.84, -0.12))
	_sphere(0.05, Color("#e0b07a"), Vector3(-0.2, 0.45, -0.27))


func _idle(t: float) -> void:
	_sway.position.y = 0.02 * sin(t * 1.8)
	_sway.rotation.z = 0.07 * sin(t * 1.1)
	for i in _arms.size():
		_arms[i].rotation.x = (-1.9 if _telling else 0.0) + 0.14 * sin(t * 1.6 + PI * float(i))
