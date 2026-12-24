class_name KapreLook
extends EnemyLook
## The Kapre: a giant of a man, dark as wet bark, with a wild mane of black hair and beard, a torn
## cream shirt, rolled trousers and a tobacco roll the size of an arm. Eyes like coals; once he is
## himself again they are green and there are flowers in his hair.

const HAIR := Color("#2c2228")
const SHIRT := Color("#eadcb8")
const COAL := Color("#ff6a2a")
## Pose -> [torso lean, right arm, left arm, elbows, head tilt, right leg, left leg, hip drop]
const POSES := {
	"walk": [-0.08, 0.1, 0.1, 0.35, 0.0, 0.0, 0.0, 0.0],
	"stomp_up": [0.22, 0.9, 0.9, 0.9, 0.1, 1.35, 0.0, 0.0],
	"stomp": [-0.28, -0.3, -0.3, 0.3, -0.1, 0.25, -0.2, 0.05],
	"reach": [0.28, 3.0, 2.8, 0.15, 0.45, 0.0, 0.0, 0.0],
	"pull": [-0.35, 1.2, 1.2, 0.3, -0.1, 0.2, -0.2, 0.04],
	"draw": [0.3, 1.25, 0.2, 1.75, 0.35, 0.0, 0.0, 0.0],
	"blow": [-0.42, -0.5, -0.5, 0.4, -0.15, 0.2, -0.2, 0.04],
	"sweep_back": [0.05, 1.3, 0.4, 0.2, 0.0, 0.3, -0.3, 0.08],
	"sweep": [-0.3, 1.3, 0.2, 0.05, 0.0, -0.3, 0.35, 0.1],
	"roar": [0.32, 1.5, 1.5, 1.0, 0.5, 0.0, 0.0, 0.0],
	"down": [-0.75, 0.9, 0.9, 0.2, -0.5, 1.2, 1.0, 0.2],
	"spent": [-0.35, 0.5, 0.5, 0.1, -0.35, 0.15, 0.1, 0.05],
	"sit": [-0.1, 0.55, 0.45, 0.9, -0.05, 1.5, 1.45, 0.33],
}

var head: Node3D = null
var torso: Node3D = null
var arms: Array[Node3D] = []
var fores: Array[Node3D] = []
var legs: Array[Node3D] = []
var shins: Array[Node3D] = []
var branch: Node3D = null

var _p := "walk"
var _yaw := 0.0
var _want_yaw := 0.0
var _hip: Node3D = null
var _eyes: Array[MeshInstance3D] = []
var _tip: MeshInstance3D = null
var _flowers: Node3D = null


func _build(_def: Dictionary) -> void:
	for a: Array in [arms, fores, legs, shins, _eyes]:
		a.clear()
	_hip = _pivot("Hip", Vector3(0, 0.46, 0))
	_sphere(0.15, Color("#5a4632"), Vector3.ZERO, _hip, 0.22)
	torso = _pivot("Torso", Vector3(0, 0.04, 0), _hip)
	_capsule(0.17, 0.42, SHIRT, Vector3(0, 0.14, 0), Vector3.ZERO, torso)
	_sphere(0.19, SHIRT.darkened(0.06), Vector3(0, 0.25, 0.01), torso, 0.24)
	_box(Vector3(0.09, 0.3, 0.04), color, Vector3(0, 0.17, -0.165), Vector3(-4, 0, 0), torso)  # the open shirt front
	_box(Vector3(0.32, 0.05, 0.3), Color("#7a4a2c"), Vector3(0, -0.02, 0), Vector3.ZERO, torso)
	for i in 6:  # the torn hem
		var a := TAU * float(i) / 6.0
		_cone(0.055, 0.13, SHIRT.darkened(0.1), Vector3(cos(a) * 0.15, -0.06, sin(a) * 0.14), Vector3(180, 0, 0), torso)
	head = _pivot("Head", Vector3(0, 0.4, -0.05), torso)
	_sphere(0.12, color, Vector3(0, 0.08, 0), head, 0.25)
	_sphere(0.15, HAIR, Vector3(0, 0.12, 0.05), head, 0.28)
	for i in 11:  # the mane
		var a := lerpf(-0.35, PI + 0.35, float(i) / 10.0)
		var d := Vector3(cos(a), 0, sin(a))
		_cone(0.065, 0.24, HAIR if i % 2 else HAIR.lightened(0.08), Vector3(d.x * 0.13, 0.13 + 0.05 * float(i % 2), 0.02 + d.z * 0.1),
				Vector3(rad_to_deg(d.z) * 1.0, 0, -rad_to_deg(d.x) * 1.25), head)
	for i in 5:
		_cone(0.055, 0.2, HAIR.lightened(0.05 * float(i % 2)), Vector3(-0.08 + 0.04 * float(i), 0.25, -0.03), Vector3(-34 + 10 * float(i % 2), 0, 24.0 - 12.0 * float(i)), head)
		_cone(0.055, 0.24, HAIR.lightened(0.04 * float(i % 2)), Vector3(-0.08 + 0.04 * float(i), -0.05 - 0.03 * float(2 - absi(i - 2)), -0.08), Vector3(168, 0, 0), head)
	_box(Vector3(0.18, 0.035, 0.05), HAIR, Vector3(0, 0.135, -0.115), Vector3.ZERO, head)
	_sphere(0.035, color.lightened(0.1), Vector3(0, 0.07, -0.13), head, 0.06)
	for s: float in [-1.0, 1.0]:
		_eyes.append(_eye(0.025, COAL, Vector3(0.05 * s, 0.1, -0.115), head))
		_sphere(0.03, color, Vector3(0.12 * s, 0.07, 0.0), head, 0.07)
	_cylinder(0.026, 0.22, Color("#8a5a34"), Vector3(0.05, 0.01, -0.22), Vector3(82, -14, 0), head)
	_tip = _part(_ball(0.034), COAL, Vector3(0.078, 0.025, -0.335), Vector3.ZERO, head, false, COAL)
	for s: float in [1.0, -1.0]:  # right first
		var arm := _pivot("Arm", Vector3(0.21 * s, 0.3, 0), torso)
		_capsule(0.075, 0.26, SHIRT.darkened(0.04), Vector3(0.015 * s, -0.08, 0), Vector3(0, 0, 8.0 * s), arm)
		var fore := _pivot("Fore", Vector3(0.03 * s, -0.21, 0), arm)
		_capsule(0.055, 0.28, color, Vector3(0, -0.1, 0), Vector3.ZERO, fore)
		_sphere(0.07, color.lightened(0.06), Vector3(0, -0.25, 0), fore, 0.13)
		arms.append(arm)
		fores.append(fore)
		var leg := _pivot("Leg", Vector3(0.09 * s, -0.02, 0), _hip)
		_capsule(0.085, 0.28, Color("#5a4632"), Vector3(0, -0.1, 0), Vector3.ZERO, leg)
		var shin := _pivot("Shin", Vector3(0, -0.21, 0), leg)
		_capsule(0.06, 0.26, color.darkened(0.06), Vector3(0, -0.09, 0), Vector3.ZERO, shin)
		_box(Vector3(0.12, 0.06, 0.22), color.darkened(0.1), Vector3(0, -0.2, -0.05), Vector3.ZERO, shin)
		legs.append(leg)
		shins.append(shin)
	branch = _pivot("Branch", Vector3(0, -0.26, 0), fores[0])
	_cylinder(0.045, 0.95, Color("#7a5a3e"), Vector3(0, -0.4, 0), Vector3.ZERO, branch)
	for i in 4:
		_cone(0.1, 0.24, Color("#5d8f48").darkened(0.1 * float(i % 2)), Vector3(0.08 * (float(i % 2) - 0.5), -0.6 - 0.09 * float(i), 0.05), Vector3(180, 0, 40.0 * (float(i % 2) - 0.5)), branch)
	branch.visible = false
	_flowers = _pivot("Flowers", Vector3(0, 0.22, 0), head)
	for i in 6:
		var a := TAU * float(i) / 6.0
		_sphere(0.032, [Color("#fff4d8"), Color("#ffb0c0"), Color("#ffd86a")][i % 3], Vector3(cos(a) * 0.12, 0.02 * float(i % 2), sin(a) * 0.12), _flowers, 0.04)
	_flowers.visible = false


static func _ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 8
	m.rings = 5
	return m


func pose(p: String) -> void:
	_p = p if POSES.has(p) else "walk"
	branch.visible = _p == "sweep_back" or _p == "sweep"


func pose_name() -> String:
	return _p


## Turns the upper body, for the sweep: -1..1 of a wide swing.
func twist(k: float) -> void:
	_want_yaw = k * 1.7


## Himself again.
func heal() -> void:
	var green := Color("#9ae87a")
	for e in _eyes:
		e.material_override = Toon.material(green, false, green)
	_flowers.visible = true
	branch.visible = false


func _idle(t: float) -> void:
	var v: Array = POSES[_p]
	var k := 0.24 if _p in ["stomp", "pull", "blow", "sweep"] else 0.12
	var step := sin(t * 3.6) if _p == "walk" else 0.0
	torso.rotation.x = lerp_angle(torso.rotation.x, float(v[0]) + 0.02 * sin(t * 1.8), k)
	_yaw = lerpf(_yaw, _want_yaw, 0.22)
	torso.rotation.y = _yaw
	head.rotation.x = lerp_angle(head.rotation.x, float(v[4]), k)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		arms[i].rotation.x = lerp_angle(arms[i].rotation.x, float(v[1 + i]) - 0.35 * step * s, k)
		arms[i].rotation.z = 0.12 * s
		fores[i].rotation.x = lerp_angle(fores[i].rotation.x, float(v[3]) * (0.35 if _p == "draw" and i == 1 else 1.0), k)
		legs[i].rotation.x = lerp_angle(legs[i].rotation.x, float(v[5 + i]) + 0.42 * step * s, k)
		var bend := 0.0 if _p == "walk" else maxf(0.0, float(v[5 + i])) * 0.95
		shins[i].rotation.x = lerp_angle(shins[i].rotation.x, -bend - maxf(0.0, -0.5 * step * s), k)
	_hip.position.y = lerpf(_hip.position.y, 0.46 - float(v[7]) + 0.012 * absf(step), k)
	_tip.scale = Vector3.ONE * ((1.9 if _p == "draw" else 1.0) + 0.15 * sin(t * 8.0))


## He is not killed: he sits down (Kapre._die puts the resting one in his place).
func die(_time: float) -> void:
	visible = false
