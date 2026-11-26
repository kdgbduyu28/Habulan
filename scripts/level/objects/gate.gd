class_name Gate
extends StaticBody3D
## Wall-sized gate on its cell. Level adds its sources (the `links` that end here); PuzzleLogic
## decides from their is_active() states and `mode`. Opening drops the collision and slides it
## 3 m down over OPEN_TIME. It closes again only when its sources say so AND no hero or enemy
## capsule overlaps its cell, so it never closes on someone walking through.

signal opened_changed(open: bool)

const COLOR := Color("#5b4636")
const HEIGHT := 3.0
const SLIDE := 3.0
const OPEN_TIME := 0.4
const LAYERS := 1 | 64  # world and camera_block
const MASK_OCCUPANTS := 2 | 4  # hero and enemy bodies

var marker_id := ""
var mode := "all"
var sources: Array = []

var _open := false
var _size := 2.0
var _home_y := 0.0
var _tween: Tween = null
var _probe := BoxShape3D.new()


func setup(m: Dictionary, size: float) -> void:
	marker_id = str(m.get("id", ""))
	mode = "any" if str(m.get("mode", "all")) == "any" else "all"
	_size = size
	collision_layer = LAYERS
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, HEIGHT, size)
	cs.shape = box
	cs.position = Vector3(0, HEIGHT * 0.5, 0)
	add_child(cs)
	add_child(LevelBuilder.box_mesh(Vector3(size * 0.98, HEIGHT, size * 0.98), Vector3(0, HEIGHT * 0.5, 0), COLOR))
	_probe.size = Vector3(size * 0.98, HEIGHT - 0.4, size * 0.98)


## A puzzle source: anything with is_active() (and usually signal active_changed).
func add_source(src: Node) -> void:
	if src == null or sources.has(src):
		return
	sources.append(src)


func is_open() -> bool:
	return _open


func _states() -> Array[bool]:
	var out: Array[bool] = []
	for s in sources:
		out.append(is_instance_valid(s) and s.has_method("is_active") and bool(s.call("is_active")))
	return out


func _ready() -> void:
	_home_y = position.y


func _physics_process(_delta: float) -> void:
	var want := PuzzleLogic.gate_open(mode, _states())
	if want and not _open:
		_set_open(true)
	elif not want and _open and not occupied():
		_set_open(false)


## True while a hero or enemy body overlaps the gate's cell.
func occupied() -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	var base := global_position - Vector3(0, position.y - _home_y, 0)
	q.transform = Transform3D(Basis.IDENTITY, base + Vector3(0, HEIGHT * 0.5, 0))
	q.collision_mask = MASK_OCCUPANTS
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _set_open(on: bool) -> void:
	_open = on
	collision_layer = 0 if on else LAYERS
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "position:y", _home_y - SLIDE if on else _home_y, OPEN_TIME)
	opened_changed.emit(on)
