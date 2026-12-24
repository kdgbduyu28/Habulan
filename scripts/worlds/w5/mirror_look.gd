class_name MirrorLook
extends EnemyLook
## Mirror double: a child-sized figure of glass plates with a bright rim. What it copied is in its
## right hand: a round lid, a slingshot or a fan of cards.

const EDGE := Color("#c8f4ff")

var _props: Dictionary = {}


func _build(_def: Dictionary) -> void:
	_plate(Vector3(0.36, 0.42, 0.16), Vector3(0, 0.56, 0))
	_plate(Vector3(0.28, 0.28, 0.2), Vector3(0, 0.95, 0), 45.0)
	for s: float in [-1.0, 1.0]:
		_eye(0.035, Color.WHITE, Vector3(s * 0.07, 0.96, -0.14))
		_plate(Vector3(0.13, 0.36, 0.13), Vector3(s * 0.11, 0.18, 0))
		_plate(Vector3(0.1, 0.36, 0.1), Vector3(s * 0.27, 0.58, -0.06), s * 14.0)
	for i in 4:  # shards that hang round it
		_box(Vector3(0.07, 0.15, 0.02), EDGE, Vector3(0.45 * cos(1.7 * i), 0.5 + 0.18 * i, 0.4 * sin(1.7 * i)), Vector3(20, 40 * i, 30))
	var lid := _pivot("Lid", Vector3(0.36, 0.5, -0.24))
	_cylinder(0.24, 0.05, Color("#b8c4cc"), Vector3.ZERO, Vector3(90, 0, 0), lid)
	_sphere(0.05, Color("#ffcf6a"), Vector3(0, 0, -0.05), lid)
	var sling := _pivot("Sling", Vector3(0.34, 0.5, -0.24))
	_box(Vector3(0.05, 0.22, 0.05), Color("#a06a3c"), Vector3(0, -0.08, 0), Vector3.ZERO, sling)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.05, 0.2, 0.05), Color("#a06a3c"), Vector3(s * 0.07, 0.1, 0), Vector3(0, 0, -s * 30.0), sling)
	_box(Vector3(0.24, 0.03, 0.03), Color("#ff8a7a"), Vector3(0, 0.18, 0.02), Vector3.ZERO, sling)
	var cards := _pivot("Cards", Vector3(0.34, 0.5, -0.24))
	for i in 3:
		_box(Vector3(0.14, 0.22, 0.02), [Color("#ff8a7a"), Color("#ffe08a"), Color("#a8f0b0")][i], Vector3(0.08 * float(i - 1), 0.06, -0.02 * i), Vector3(0, 0, -22.0 * float(i - 1)), cards)
	_props = {"rush": lid, "sling": sling, "cards": cards}
	hold("rush")


func _plate(dims: Vector3, at: Vector3, tilt := 0.0) -> void:
	var p := _box(dims, color, at, Vector3(0, 0, tilt))
	p.material_override = Toon.material(color, true, color * 0.35)
	_box(Vector3(dims.x * 0.16, dims.y * 0.82, 0.01), EDGE, at + Vector3(-dims.x * 0.18, 0, -dims.z * 0.5 - 0.005), Vector3(0, 0, tilt - 12.0))


func hold(what: String) -> void:
	for k in _props:
		(_props[k] as Node3D).visible = k == what


func _idle(t: float) -> void:
	_sway.position.y = 0.03 + 0.03 * sin(t * 2.4)
	_sway.rotation.y = 0.12 * sin(t * 1.4)
