class_name DuwendeLook
extends EnemyLook
## The little people under the roots: long ears, big brown eyes, a toothy grin, a tied headwrap,
## a worn vest and bare feet. Villagers are dressed from their marker (dress()); the King is a
## KingLook. Look units: 1.1 tall, nose toward -Z.

const SKIN := Color("#b98a5e")
const TOOTH := Color("#fff4d8")

var skin := SKIN
var vest := Color("#6b4a30")
var live := false

var head: Node3D = null
var arm_l: Node3D = null
var arm_r: Node3D = null


## A villager from its marker: `color` (headwrap), `vest`, `skin`, `beard`, `bun`, `prop`
## ("lantern" | "ladle" | "cane").
func dress(m: Dictionary) -> void:
	live = true
	build({
		"color": str(m.get("color", "#c8372d")), "vest": str(m.get("vest", "#6b4a30")), "skin": str(m.get("skin", "#b98a5e")),
		"beard": bool(m.get("beard", false)), "bun": bool(m.get("bun", false)), "prop": str(m.get("prop", "")),
	}, UNIT)


func _process(delta: float) -> void:
	if live:
		idle(delta)


func _build(def: Dictionary) -> void:
	skin = Color.html(str(def.get("skin", "#b98a5e")))
	vest = Color.html(str(def.get("vest", "#6b4a30")))
	_body_parts()
	_head_parts(def)
	match str(def.get("prop", "")):
		"lantern":
			_lantern(arm_r)
		"ladle":
			_cylinder(0.02, 0.4, Color("#8a6442"), Vector3(0, -0.34, -0.12), Vector3(-60, 0, 0), arm_r)
			_sphere(0.06, Color("#aeb6c0"), Vector3(0, -0.24, -0.32), arm_r, 0.08)
		"cane":
			_cylinder(0.025, 0.7, Color("#8a6442"), Vector3(0, -0.36, -0.1), Vector3(-5, 0, 0), arm_r)


func _body_parts() -> void:
	for s: float in [-1.0, 1.0]:
		_cylinder(0.055, 0.24, skin.darkened(0.08), Vector3(0.1 * s, 0.14, 0))
		_box(Vector3(0.14, 0.06, 0.26), skin, Vector3(0.11 * s, 0.03, -0.05), Vector3(0, -10.0 * s, 0))
	_cylinder(0.17, 0.16, Color("#3a3230"), Vector3(0, 0.29, 0))
	_capsule(0.18, 0.42, skin, Vector3(0, 0.45, 0))
	for s: float in [-1.0, 1.0]:  # the open vest
		_box(Vector3(0.13, 0.32, 0.34), vest, Vector3(0.12 * s, 0.47, 0.0), Vector3(0, 0, 3.0 * s))
	_box(Vector3(0.38, 0.05, 0.35), Color("#4a3322"), Vector3(0, 0.34, 0))
	arm_l = _arm(-1.0)
	arm_r = _arm(1.0)


func _arm(s: float) -> Node3D:
	var arm := _pivot("ArmR" if s > 0.0 else "ArmL", Vector3(0.21 * s, 0.58, 0))
	_cylinder(0.045, 0.3, skin, Vector3(0.02 * s, -0.14, -0.02), Vector3(-10, 0, 8.0 * s), arm)
	_sphere(0.065, skin.lightened(0.05), Vector3(0.04 * s, -0.31, -0.05), arm)
	return arm


func _head_parts(def: Dictionary) -> void:
	head = _pivot("Head", Vector3(0, 0.8, -0.02))
	_sphere(0.26, skin, Vector3.ZERO, head, 0.46)
	_sphere(0.07, skin.lightened(0.1), Vector3(0, -0.02, -0.26), head)
	for s: float in [-1.0, 1.0]:
		_cone(0.09, 0.42, skin, Vector3(0.38 * s, 0.05, 0.03), Vector3(0, 0, -72.0 * s), head)
		_part(_ball(0.075), Color.WHITE, Vector3(0.1 * s, 0.05, -0.2), Vector3.ZERO, head, false)
		_part(_ball(0.045), Color("#5b3418"), Vector3(0.1 * s, 0.045, -0.255), Vector3.ZERO, head, false)
		_part(_brow(), Color("#2a1c14"), Vector3(0.1 * s, 0.145, -0.23), Vector3(0, 0, -12.0 * s), head, false)
	var grin := BoxMesh.new()
	grin.size = Vector3(0.2, 0.06, 0.03)
	_part(grin, Color("#4a1f1a"), Vector3(0, -0.11, -0.215), Vector3.ZERO, head, false)
	for i in 4:
		var t := BoxMesh.new()
		t.size = Vector3(0.036, 0.035, 0.03)
		_part(t, TOOTH, Vector3(-0.069 + 0.046 * float(i), -0.097, -0.225), Vector3.ZERO, head, false)
	# The headwrap, knotted at the back.
	_sphere(0.275, color, Vector3(0, 0.1, 0.02), head, 0.34)
	_cylinder(0.272, 0.07, color.darkened(0.2), Vector3(0, 0.1, 0.0), Vector3(6, 0, 0), head)
	_box(Vector3(0.1, 0.1, 0.08), color.darkened(0.1), Vector3(0, 0.1, 0.29), Vector3.ZERO, head)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.24, 0.02), color, Vector3(0.05 * s, -0.03, 0.32), Vector3(16, 0, 14.0 * s), head)
	if bool(def.get("beard", false)):
		_cone(0.15, 0.36, Color("#e8e0d0"), Vector3(0, -0.28, -0.16), Vector3(168, 0, 0), head)
	if bool(def.get("bun", false)):
		_sphere(0.12, Color("#8a8078"), Vector3(0, 0.3, 0.08), head)


static func _ball(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	return sm


static func _brow() -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(0.13, 0.035, 0.04)
	return b


func _lantern(arm: Node3D) -> void:
	var gold := Color("#e0a526")
	_box(Vector3(0.14, 0.03, 0.14), gold, Vector3(0.04, -0.38, -0.1), Vector3.ZERO, arm)
	_box(Vector3(0.14, 0.03, 0.14), gold, Vector3(0.04, -0.58, -0.1), Vector3.ZERO, arm)
	var glow := BoxMesh.new()
	glow.size = Vector3(0.1, 0.18, 0.1)
	_part(glow, Color("#ffce6a"), Vector3(0.04, -0.48, -0.1), Vector3.ZERO, arm, false, Color("#ffce6a"))


func _idle(t: float) -> void:
	_sway.position.y = 0.012 * sin(t * 2.4)
	if head != null:
		head.rotation.z = 0.06 * sin(t * 1.1)
		head.rotation.y = 0.12 * sin(t * 0.6)
