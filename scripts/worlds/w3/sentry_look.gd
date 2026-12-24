class_name SentryLook
extends EnemyLook
## Stone sentry: a squat guardian carved from one boulder, arms folded until it wakes, with
## moss on its shoulders and a slit of blue light for eyes.

var _arms: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []


func _build(_def: Dictionary) -> void:
	_arms.clear()
	_eyes.clear()
	_box(Vector3(0.62, 0.5, 0.44), color, Vector3(0, 0.45, 0))
	_box(Vector3(0.7, 0.2, 0.5), color.darkened(0.14), Vector3(0, 0.1, 0))
	_box(Vector3(0.46, 0.36, 0.38), color.lightened(0.07), Vector3(0, 0.88, -0.02))
	_box(Vector3(0.52, 0.08, 0.44), color.darkened(0.2), Vector3(0, 1.02, -0.03))
	_sphere(0.17, Color("#5f7a45"), Vector3(0.26, 0.72, 0.06), null, 0.12)
	_sphere(0.12, Color("#6d8a4c"), Vector3(-0.14, 1.08, 0.04), null, 0.08)
	_cylinder(0.1, 0.05, color.darkened(0.25), Vector3(0, 0.5, -0.23), Vector3(90, 0, 0))
	for s: float in [-1.0, 1.0]:
		_eyes.append(_eye(0.035, Color("#7fd8ff"), Vector3(0.1 * s, 0.9, -0.21)))
		var arm := _pivot("Arm", Vector3(0.38 * s, 0.64, 0))
		_box(Vector3(0.18, 0.46, 0.22), color.darkened(0.08), Vector3(0, -0.18, 0), Vector3.ZERO, arm)
		_box(Vector3(0.24, 0.2, 0.28), color.lightened(0.04), Vector3(0, -0.46, 0), Vector3.ZERO, arm)
		_arms.append(arm)
	pose("idle")


func pose(state: String) -> void:
	var x := 0.0
	match state:
		"idle":
			x = -38.0
		"windup":
			x = -165.0
		"attack":
			x = -40.0
	for e in _eyes:
		e.visible = state != "idle"
	for a in _arms:
		if is_inside_tree():
			a.create_tween().tween_property(a, "rotation_degrees:x", x, 0.1 if state == "attack" else 0.3)
		else:
			a.rotation_degrees.x = x


func _idle(t: float) -> void:
	if not _eyes.is_empty() and _eyes[0].visible:
		_sway.rotation.z = deg_to_rad(4.0) * sin(t * 4.0)
