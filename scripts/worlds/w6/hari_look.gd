class_name HariLook
extends EnemyLook
## Hari ng Kadiliman: a king made of the dark behind other things. Horned crown, a visor with one
## long light in it, a cloak that never settles, a sword as long as he is, and a rack of shadow
## blades that rise behind him before he throws them.
## Poses: walk, blades, cleave, swing, rise, dash, call, down, spent.

const VOID := Color("#2a1840")
const GOLD := Color("#c9973c")
const LIGHT := Color("#ff4ad0")
const BLADES := 5

var blades: Array[Node3D] = []

var _torso: Node3D = null
var _head: Node3D = null
var _sword: Node3D = null
var _off: Node3D = null
var _cloak: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _pose := "walk"
var _rack_t := 0.0


func _build(_def: Dictionary) -> void:
	blades.clear()
	_cloak.clear()
	_legs.clear()
	for s: float in [-1.0, 1.0]:
		var leg := _pivot("Leg", Vector3(0.1 * s, 0.46, 0))
		_capsule(0.07, 0.46, color, Vector3(0, -0.2, 0), Vector3.ZERO, leg)
		_box(Vector3(0.12, 0.2, 0.16), VOID, Vector3(0, -0.34, -0.02), Vector3.ZERO, leg)
		_legs.append(leg)
	_torso = _pivot("Torso", Vector3(0, 0.46, 0))
	_capsule(0.16, 0.46, color, Vector3(0, 0.18, 0), Vector3.ZERO, _torso)
	_box(Vector3(0.34, 0.2, 0.22), VOID.lightened(0.08), Vector3(0, 0.29, 0), Vector3.ZERO, _torso)
	for i in 3:  # ribs of old gold
		_box(Vector3(0.26 - 0.04 * float(i), 0.025, 0.03), GOLD, Vector3(0, 0.33 - 0.08 * float(i), -0.13), Vector3.ZERO, _torso)
	_eye(0.045, LIGHT, Vector3(0, 0.27, -0.14), _torso)
	for s: float in [-1.0, 1.0]:
		_sphere(0.11, VOID.lightened(0.1), Vector3(0.23 * s, 0.37, 0), _torso, 0.16)
		for k in 3:
			_cone(0.04, 0.22 - 0.04 * float(k), GOLD, Vector3((0.21 + 0.07 * float(k)) * s, 0.46 - 0.04 * float(k), 0.02), Vector3(8, 0, (-18.0 - 22.0 * float(k)) * s), _torso)
	_head = _pivot("Head", Vector3(0, 0.44, 0), _torso)
	_capsule(0.1, 0.26, VOID.lightened(0.06), Vector3(0, 0.07, 0), Vector3.ZERO, _head)
	_cone(0.08, 0.16, VOID.lightened(0.06), Vector3(0, -0.02, -0.05), Vector3(165, 0, 0), _head)
	_box(Vector3(0.14, 0.022, 0.03), LIGHT, Vector3(0, 0.09, -0.095), Vector3.ZERO, _head).material_override = Toon.material(LIGHT, false, LIGHT)
	_cylinder(0.115, 0.05, GOLD, Vector3(0, 0.17, 0), Vector3.ZERO, _head)
	for i in 7:  # the crown: tall at the sides, like horns
		var a := deg_to_rad(-105.0 + 35.0 * float(i))
		var tall := 0.14 + 0.2 * absf(sin(a)) * absf(sin(a))
		_cone(0.03, tall, GOLD.lightened(0.12), Vector3(sin(a) * 0.11, 0.18 + tall * 0.5, -cos(a) * 0.1), Vector3(-8.0 * cos(a), 0, -16.0 * sin(a)), _head)
	for i in 7:
		var a := deg_to_rad(-78.0 + 26.0 * float(i))
		var p := _pivot("Cloak", Vector3(sin(a) * 0.2, 0.34, cos(a) * 0.13), _torso)
		_capsule(0.075, 0.74 - 0.05 * absf(float(i) - 3.0), color.darkened(0.2 + 0.1 * float(i % 2)), Vector3(0, -0.36, 0.05), Vector3(-6, 0, 0), p)
		_cone(0.06, 0.22, LIGHT.darkened(0.45), Vector3(0, -0.78, 0.1), Vector3(176, 0, 0), p)
		_cloak.append(p)
	_sword = _pivot("SwordArm", Vector3(0.24, 0.35, 0), _torso)
	_capsule(0.05, 0.36, color.lightened(0.05), Vector3(0.03, -0.15, 0), Vector3.ZERO, _sword)
	var grip := _pivot("Grip", Vector3(0.04, -0.33, -0.02), _sword)
	_cylinder(0.02, 0.18, GOLD, Vector3.ZERO, Vector3(90, 0, 0), grip)
	_box(Vector3(0.24, 0.05, 0.04), GOLD, Vector3(0, 0, -0.1), Vector3.ZERO, grip)
	_box(Vector3(0.025, 0.1, 0.86), VOID.lightened(0.05), Vector3(0, 0, -0.55), Vector3.ZERO, grip)
	var edge := _box(Vector3(0.012, 0.12, 0.82), LIGHT, Vector3(0, -0.012, -0.56), Vector3.ZERO, grip)
	edge.material_override = Toon.material(LIGHT.darkened(0.2), false, LIGHT * 0.9)
	_cone(0.055, 0.16, LIGHT, Vector3(0, 0, -1.04), Vector3(-90, 0, 0), grip)
	_off = _pivot("OffArm", Vector3(-0.24, 0.35, 0), _torso)
	_capsule(0.05, 0.38, color.lightened(0.05), Vector3(-0.03, -0.16, 0), Vector3.ZERO, _off)
	for k in 3:
		_cone(0.018, 0.12, GOLD, Vector3(-0.06 + 0.03 * float(k), -0.4, -0.03), Vector3(170, 0, 0), _off)
	for i in BLADES:
		var a := deg_to_rad(-60.0 + 30.0 * float(i))
		var b := _pivot("Blade", Vector3(sin(a) * 0.62, 0.72 + cos(a) * 0.5, 0.2))
		b.rotation = Vector3(0, 0, -a)
		var m := _cone(0.055, 0.5, LIGHT, Vector3.ZERO, Vector3.ZERO, b)
		m.material_override = Toon.material(Color("#5a1f7a"), false, LIGHT * 0.75)
		b.scale = Vector3.ONE * 0.01
		blades.append(b)


func pose(p: String) -> void:
	_pose = p


func current_pose() -> String:
	return _pose


func _idle(t: float) -> void:
	var lean := 0.0
	var twist := 0.0
	var sword := -12.0
	var off := 6.0
	var step := 0.0
	var lift := 0.0
	var nod := 0.0
	var rack := 0.0
	match _pose:
		"walk":
			step = 22.0 * sin(t * 4.6)
			lean = -3.0
		"blades":
			off = 150.0
			rack = 1.0
			nod = 8.0
			lift = 0.06
		"cleave":
			sword = 168.0
			twist = -34.0
			lean = 10.0
		"swing":
			sword = 38.0
			twist = 46.0
			lean = -20.0
		"rise":
			off = 100.0
			sword = 100.0
			lift = 0.14 + 0.02 * sin(t * 12.0)
			nod = -16.0
		"dash":
			lean = -40.0
			sword = 78.0
			step = 40.0
		"call":
			off = 165.0
			sword = 20.0
			lift = 0.2 + 0.02 * sin(t * 15.0)
			nod = 18.0
		"down":
			lean = -46.0
			off = 40.0
			sword = 30.0
			lift = -0.2
			nod = -24.0 + 4.0 * sin(t * 4.0)
		"spent":
			lean = -20.0
			sword = 24.0
			nod = -18.0 + 5.0 * sin(t * 5.0)
			lift = -0.05
	var quick := 0.5 if _pose == "swing" or _pose == "dash" else 0.18
	_sway.position.y = lerpf(_sway.position.y, lift, 0.12)
	_torso.rotation_degrees.x = lerpf(_torso.rotation_degrees.x, lean, quick)
	_torso.rotation_degrees.y = lerpf(_torso.rotation_degrees.y, twist, quick)
	_head.rotation_degrees.x = lerpf(_head.rotation_degrees.x, nod, 0.2)
	_sword.rotation_degrees.x = lerpf(_sword.rotation_degrees.x, sword, quick)
	_off.rotation_degrees.x = lerpf(_off.rotation_degrees.x, off, 0.2)
	_legs[0].rotation_degrees.x = lerpf(_legs[0].rotation_degrees.x, step, 0.3)
	_legs[1].rotation_degrees.x = lerpf(_legs[1].rotation_degrees.x, -step, 0.3)
	for i in _cloak.size():
		var flare := 58.0 if _pose == "dash" else (22.0 if lift > 0.1 else 8.0)
		_cloak[i].rotation_degrees.x = -flare - 6.0 * sin(t * 2.2 + float(i) * 0.9)
	if rack <= 0.0:
		_rack_t = t
	for i in blades.size():  # one after another, left to right
		var up := clampf((t - _rack_t) * 7.0 - 0.7 * float(i), 0.0, 1.0)
		blades[i].scale = blades[i].scale.lerp(Vector3.ONE * maxf(0.01, up), 0.3)
