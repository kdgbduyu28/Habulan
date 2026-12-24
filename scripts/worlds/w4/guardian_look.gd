class_name GuardianLook
extends EnemyLook
## Root guardian: a barrel of bark on root legs, long arms that end in clubs, moss on the
## shoulders, and two knots of sap: one in the chest behind bark ribs, one on the back.

const KNOT := Color("#ffb23a")

var chest: MeshInstance3D = null
var arms: Array[Node3D] = []

var _arm := 0.0
var _lean := 0.0
var _open := false


func _build(_def: Dictionary) -> void:
	arms.clear()
	_capsule(0.27, 0.72, color, Vector3(0, 0.6, 0), Vector3(8, 0, 0))
	_sphere(0.3, color.lightened(0.07), Vector3(0, 0.78, 0.0), null, 0.42)
	for i in 3:
		_box(Vector3(0.38 - 0.05 * float(i), 0.045, 0.08), color.darkened(0.35), Vector3(0, 0.66 - 0.09 * float(i), -0.27), Vector3.ZERO)
	chest = _part(_ball(0.11), KNOT, Vector3(0, 0.57, -0.25), Vector3.ZERO, null, false, KNOT)
	_part(_ball(0.15), KNOT, Vector3(0, 0.68, 0.27), Vector3.ZERO, null, false, KNOT)
	var head := _pivot("Head", Vector3(0, 0.98, -0.1))
	_box(Vector3(0.3, 0.24, 0.26), color.darkened(0.1), Vector3.ZERO, Vector3(10, 0, 0), head)
	_box(Vector3(0.36, 0.07, 0.14), color.darkened(0.35), Vector3(0, 0.09, -0.11), Vector3(12, 0, 0), head)
	for s: float in [-1.0, 1.0]:
		_eye(0.035, Color("#ffe27a"), Vector3(0.08 * s, 0.02, -0.14), head)
		_cone(0.05, 0.3, color.darkened(0.2), Vector3(0.13 * s, 0.22, 0.02), Vector3(0, 0, -26.0 * s), head)
		_sphere(0.17, accent, Vector3(0.31 * s, 0.9, 0.02), null, 0.2)
		var arm := _pivot("Arm", Vector3(0.36 * s, 0.84, 0.0))
		_capsule(0.08, 0.42, color.darkened(0.08), Vector3(0.05 * s, -0.17, -0.02), Vector3(0, 0, 14.0 * s), arm)
		_capsule(0.1, 0.36, color, Vector3(0.08 * s, -0.42, -0.1), Vector3(30, 0, 0), arm)
		_sphere(0.15, color.darkened(0.22), Vector3(0.08 * s, -0.58, -0.2), arm, 0.28)
		arms.append(arm)
		for k: float in [-1.0, 1.0]:
			_capsule(0.07, 0.34, color.darkened(0.25), Vector3((0.15 + 0.03 * k) * s, 0.14, 0.13 * k), Vector3(-24.0 * k, 0, 18.0 * s))


static func _ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 6
	return m


func pose(p: String) -> void:
	_arm = {"windup": 2.7, "attack": 0.7, "recover": 0.35, "call": 3.0, "stagger": -0.5}.get(p, 0.0)
	_lean = {"windup": 0.22, "attack": -0.5, "recover": -0.32, "stagger": 0.4}.get(p, 0.0)


func open_chest(on: bool) -> void:
	_open = on


func _idle(t: float) -> void:
	for i in arms.size():
		arms[i].rotation.x = lerp_angle(arms[i].rotation.x, _arm + (0.3 * sin(t * 4.0 + PI * float(i)) if _arm == 0.0 else 0.0), 0.2)
	_sway.rotation.x = lerp_angle(_sway.rotation.x, _lean, 0.16)
	var want := 1.5 + 0.2 * sin(t * 9.0) if _open else 0.35
	chest.scale = chest.scale.lerp(Vector3.ONE * want, 0.2)
