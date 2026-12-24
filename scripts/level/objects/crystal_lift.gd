class_name CrystalLift
extends Node3D
## The duwende lift (marker `lift`: `to` [col, row]). Dark until every linked crystal is in; then
## stepping on either pad carries the hero to the other one. The hero must step off before a pad
## carries them again.

const REACH := 0.75
const SPEED := 3.6
const DARK := Color("#5a5468")
const LIT := Color("#b98cff")

var marker_id := ""
var mode := "all"
var sources: Array = []
var dest := Vector3.ZERO

var look := ""

var _on := false
var _armed := true
var _far_pad: Node3D = null
var _gems: Array[MeshInstance3D] = []


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	mode = "any" if str(m.get("mode", "all")) == "any" else "all"
	add_to_group("lift")
	look = str(m.get("look", ""))
	var at := LayoutValidator.cell_of(m)
	var to := LayoutValidator.to_cell(m)
	var here := l.world_pos(at.x, at.y, float(LevelBuilder.floor_height(l.cell_at(at.x, at.y))))
	dest = l.world_pos(to.x, to.y, float(LevelBuilder.floor_height(l.cell_at(to.x, to.y))))
	_pad(self)
	_far_pad = Node3D.new()
	_far_pad.position = dest - here
	add_child(_far_pad)
	_pad(_far_pad)


func _pad(parent: Node3D) -> void:
	var pen := MeshPen.new()
	if look == "cliff":
		# A plank platform hung from a timber crane.
		for i in 5:
			pen.box(Vector3(-0.72 + 0.36 * float(i), 0.07, 0), Vector3(0.33, 0.13, 1.8), Color("#8a6442").darkened(0.08 * float(i % 2)))
		for s: float in [-1.0, 1.0]:
			pen.box(Vector3(0.95 * s, 1.5, 0.95), Vector3(0.14, 3.0, 0.14), Color("#5b4028"))
			pen.tube([Vector3(0.8 * s, 0.1, 0.8), Vector3(0.3 * s, 2.9, 0.9)], 0.04, 0.04, 4, Color("#d8b77a"))
		pen.box(Vector3(0, 3.0, 0.95), Vector3(2.2, 0.16, 0.18), Color("#5b4028"))
	else:
		BurrowLook.gear(pen, Vector3(0, 0.07, 0), 0.95, 0.14, 12, Color("#a3763c"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	parent.add_child(mi)
	for i in 3:
		var a := TAU * float(i) / 3.0
		var gem := LevelBuilder.box_mesh(Vector3(0.2, 0.2, 0.2), Vector3(cos(a) * 0.6, 0.18, sin(a) * 0.6), DARK)
		gem.rotation = Vector3(0.6, a, 0.6)
		parent.add_child(gem)
		_gems.append(gem)


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)


func is_on() -> bool:
	return _on


func _physics_process(_delta: float) -> void:
	var states: Array[bool] = []
	for s in sources:
		states.append(is_instance_valid(s) and bool(s.call("is_active")))
	if not _on and PuzzleLogic.gate_open(mode, states):
		_on = true
		Audio.sfx("gate", 1.2)
	for i in _gems.size():
		var lit: bool = _on or (i % 3 < states.size() and states[i % 3])
		_gems[i].material_override = Toon.material(LIT if lit else DARK, false, LIT if lit else Color.BLACK)
	var hero := Hero.current(get_tree())
	if hero == null or not _on or hero.state == Hero.State.RIDE:
		return
	var low := _near(hero, global_position)
	var high := _near(hero, dest)
	if not low and not high:
		_armed = true
	elif _armed and hero.is_on_floor():
		carry(hero, low)


func _near(hero: Hero, p: Vector3) -> bool:
	var d := hero.global_position - p
	return absf(d.y) < 0.7 and Vector2(d.x, d.z).length() < REACH


## Up first and then across, or across and then down, so the ride never cuts through the ledge.
func carry(hero: Hero, to_far: bool) -> void:
	var a := hero.global_position
	var b := (dest if to_far else global_position) + Vector3.UP * 0.05
	var top := maxf(a.y, b.y) + 0.4
	var p1 := Vector3(a.x, top, a.z)
	var p2 := Vector3(b.x, top, b.z)
	var legs := [a.distance_to(p1), p1.distance_to(p2), p2.distance_to(b)]
	var total: float = maxf(0.1, legs[0] + legs[1] + legs[2])
	var path := func(t: float) -> Vector3:
		var s: float = t * total
		if s < legs[0]:
			return a.lerp(p1, s / legs[0])
		s -= legs[0]
		if s < legs[1]:
			return p1.lerp(p2, s / legs[1])
		return p2.lerp(b, clampf((s - legs[1]) / maxf(legs[2], 0.001), 0.0, 1.0))
	if hero.traversal.start_ride(path, total / SPEED, b - Vector3.UP * 0.05):
		_armed = false
		Audio.sfx("gate", 1.5)
