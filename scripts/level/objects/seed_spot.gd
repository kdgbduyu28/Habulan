class_name SeedSpot
extends Node3D
## A patch of soil by a cliff. A hit with element "seed" grows a vine: a Ladder (Plan 1 class)
## from this cell's floor up `top` levels, facing `dir` going up (default "n"). A puzzle source,
## active once grown.

signal active_changed(on: bool)

const SOIL := Color("#5a4630")
const VINE := Color("#4f8a3a")

var marker_id := ""
var top := 1
var dir := "n"
var vine: Ladder = null

var _size := 2.0
var _base := 0
var _grown := false


func setup(m: Dictionary, size: float, base: int) -> void:
	marker_id = str(m.get("id", ""))
	top = maxi(1, int(m.get("top", 1)))
	dir = str(m.get("dir", "n"))
	if not ["n", "e", "s", "w"].has(dir):
		dir = "n"
	_size = size
	_base = base
	var d := Ladder.dir_vector(dir)
	var at := d * (size * 0.5 - 0.35)
	add_child(LevelBuilder.box_mesh(Vector3(0.7, 0.12, 0.7), at + Vector3(0, 0.06, 0), SOIL))
	add_child(LevelBuilder.make_hurtbox(self, Vector3(1.0, 0.8, 1.0), at + Vector3(0, 0.4, 0)))


func is_active() -> bool:
	return _grown


func take_hit(info: HitInfo) -> void:
	if _grown or info == null or info.element != "seed":
		return
	_grown = true
	_grow.call_deferred()
	active_changed.emit(true)


func _grow() -> void:
	vine = LevelBuilder.make_ladder_area(Vector3.ZERO, _base, top, dir, _size)
	vine.name = "Vine"
	vine.position = Vector3.ZERO
	add_child(vine)
	var d := Ladder.dir_vector(dir)
	var face := d * (_size * 0.5 - 0.12)
	for side: float in [-0.3, 0.3]:
		var lateral := Vector3(d.z, 0, -d.x) * side
		add_child(LevelBuilder.box_mesh(Vector3(0.1, float(top), 0.1), face + lateral + Vector3(0, float(top) * 0.5, 0), VINE))
	for i in top * 3:
		add_child(LevelBuilder.box_mesh(Vector3(0.3, 0.08, 0.2), face + Vector3(0, 0.3 + float(i) * 0.33, 0), VINE.lightened(0.2)))
