class_name TikbalangLook
extends EnemyLook
## The Tikbalang: a tall man's body on long bent horse's legs, a horse's head with a wild mane,
## beads at the neck and eyes like coals. Poses: walk, paw, run, rear, kick, down, spent.

const MANE := Color("#d8562e")
const COAL := Color("#ff7a2a")

var head: Node3D = null

var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _torso: Node3D = null
var _pose := "walk"


func _build(_def: Dictionary) -> void:
	_arms.clear()
	_legs.clear()
	_torso = _pivot("Torso", Vector3(0, 0.56, 0))
	_capsule(0.13, 0.42, color, Vector3(0, 0.17, 0), Vector3.ZERO, _torso)
	_sphere(0.16, color.lightened(0.06), Vector3(0, 0.27, -0.01), _torso, 0.24)
	_cylinder(0.14, 0.12, Color("#7a2e24"), Vector3(0, -0.02, 0), Vector3.ZERO, _torso)
	for i in 5:
		var a := deg_to_rad(-70.0 + 35.0 * float(i))
		_sphere(0.022, Color("#e0a526") if i % 2 else Color("#c8372d"), Vector3(sin(a) * 0.12, 0.35 - 0.05 * cos(a), -cos(a) * 0.14), _torso)
	head = _pivot("Head", Vector3(0, 0.44, -0.03), _torso)
	_capsule(0.07, 0.24, color, Vector3(0, 0.06, -0.02), Vector3(-25, 0, 0), head)
	_capsule(0.075, 0.32, color.lightened(0.05), Vector3(0, 0.19, -0.16), Vector3(-62, 0, 0), head)
	_sphere(0.065, color.lightened(0.25), Vector3(0, 0.12, -0.3), head, 0.1)
	for s: float in [-1.0, 1.0]:
		_cone(0.03, 0.12, color, Vector3(0.05 * s, 0.33, -0.04), Vector3(8, 0, -14.0 * s), head)
		_eye(0.028, COAL, Vector3(0.062 * s, 0.23, -0.15), head)
	for i in 6:
		_cone(0.055, 0.17, MANE, Vector3(0, 0.33 - 0.075 * float(i), 0.03 + 0.022 * float(i)), Vector3(115.0 - 6.0 * float(i), 0, 14.0 * (float(i % 2) - 0.5)), head)
	for s: float in [-1.0, 1.0]:
		var arm := _pivot("Arm", Vector3(0.17 * s, 0.3, 0), _torso)
		_capsule(0.042, 0.32, color, Vector3(0.02 * s, -0.13, 0), Vector3(0, 0, 6.0 * s), arm)
		_capsule(0.036, 0.3, color.darkened(0.12), Vector3(0.04 * s, -0.36, -0.03), Vector3(12, 0, 0), arm)
		_sphere(0.048, accent, Vector3(0.04 * s, -0.52, -0.06), arm)
		_arms.append(arm)
		var leg := _pivot("Leg", Vector3(0.09 * s, 0.56, 0.02))
		_capsule(0.065, 0.3, color.darkened(0.06), Vector3(0, -0.12, -0.03), Vector3(18, 0, 0), leg)
		_capsule(0.042, 0.3, color.darkened(0.14), Vector3(0, -0.33, 0.03), Vector3(-24, 0, 0), leg)
		_cylinder(0.055, 0.09, Color("#1c1620"), Vector3(0, -0.5, -0.03), Vector3.ZERO, leg)
		_legs.append(leg)
	_capsule(0.035, 0.36, MANE, Vector3(0, 0.44, 0.2), Vector3(-28, 0, 0))


func pose(p: String) -> void:
	_pose = p


func current_pose() -> String:
	return _pose


func _idle(t: float) -> void:
	var lean := 0.0
	var step := 0.0
	var arm := -10.0
	var nod := 0.0
	var lift := 0.0
	match _pose:
		"walk":
			step = 26.0 * sin(t * 6.0)
			lean = -5.0
		"paw":
			lean = -22.0
			arm = 28.0
			nod = -14.0 + 6.0 * sin(t * 9.0)
			step = 0.0
		"run":
			step = 58.0 * sin(t * 17.0)
			lean = -34.0
			arm = 50.0
			nod = 12.0
			lift = 0.05 * absf(sin(t * 17.0))
		"rear":
			lean = 16.0
			arm = -120.0 + 8.0 * sin(t * 20.0)
			nod = 20.0
		"kick":
			lean = -50.0
			arm = -60.0
			lift = 0.12
		"down":
			lean = -38.0
			arm = 20.0
			nod = -30.0 + 5.0 * sin(t * 4.0)
			lift = -0.12
		"spent":
			lean = -16.0
			arm = 4.0
			nod = -18.0 + 6.0 * sin(t * 5.0)
	_sway.position.y = move_toward(_sway.position.y, lift, 0.03)
	_torso.rotation_degrees.x = lerpf(_torso.rotation_degrees.x, lean, 0.25)
	head.rotation_degrees.x = lerpf(head.rotation_degrees.x, nod, 0.25)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		_arms[i].rotation_degrees.x = lerpf(_arms[i].rotation_degrees.x, arm - step * 0.5 * s, 0.3)
		var want := step * s
		if _pose == "paw" and i == 0:
			want = 34.0 + 26.0 * sin(t * 11.0)  # one hoof scrapes the ground
		elif _pose == "kick":
			want = -95.0
		_legs[i].rotation_degrees.x = lerpf(_legs[i].rotation_degrees.x, want, 0.35)
