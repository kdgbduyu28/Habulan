class_name HarrierLook
extends EnemyLook
## Ridge harrier: a broad brown hawk with a hooked beak, barred wings and a fanned tail.

var wings: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	wings.clear()
	_capsule(0.2, 0.7, color, Vector3(0, 0.5, 0.05), Vector3(-68, 0, 0))
	_sphere(0.17, Color("#e8dcc4"), Vector3(0, 0.47, -0.14), null, 0.28)
	var head := _pivot("Head", Vector3(0, 0.68, -0.32))
	_sphere(0.15, color.lightened(0.15), Vector3.ZERO, head)
	_cone(0.06, 0.18, Color("#e0a526"), Vector3(0, -0.03, -0.18), Vector3(-108, 0, 0), head)
	for s: float in [-1.0, 1.0]:
		_eye(0.035, Color("#ffd23a"), Vector3(0.09 * s, 0.04, -0.1), head)
		_box(Vector3(0.09, 0.02, 0.05), accent, Vector3(0.09 * s, 0.085, -0.1), Vector3(0, 0, -14.0 * s), head)
		var w := _pivot("Wing", Vector3(0.16 * s, 0.56, 0.0))
		_box(Vector3(0.6, 0.04, 0.42), color.darkened(0.1), Vector3(0.32 * s, 0, 0.02), Vector3.ZERO, w)
		for i in 4:
			_box(Vector3(0.34, 0.025, 0.09), accent if i % 2 else color.lightened(0.1), Vector3(0.76 * s, -0.01, -0.13 + 0.11 * float(i)), Vector3(0, 9.0 * s * float(i - 1), 0), w)
		wings.append(w)
		_cone(0.03, 0.14, Color("#e0a526"), Vector3(0.08 * s, 0.28, 0.02), Vector3(180, 0, 0))
	for i in 3:
		_box(Vector3(0.11, 0.025, 0.36), color.darkened(0.15 * float(i % 2)), Vector3(0.09 * float(i - 1), 0.42, 0.48), Vector3(8, 14.0 * float(i - 1), 0))


func _idle(t: float) -> void:
	var flap := deg_to_rad(30.0) * sin(t * 13.0)
	_sway.position.y = -0.04 * sin(t * 13.0)
	for w in wings:
		w.rotation.z = flap * signf(w.position.x)
