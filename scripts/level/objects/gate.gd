class_name Gate
extends StaticBody3D
## Wall-sized gate on its cell. Level adds its sources (the `links` that end here); PuzzleLogic
## decides from their is_active() states and `mode`. Opening drops the collision and slides it
## 3 m down over OPEN_TIME. It closes again only when its sources say so AND no hero or enemy
## capsule or PushableBlock overlaps its cell, so it never closes on someone walking through.
## While closing it rises with no collision; the collision returns only when the rise ends with
## the cell still clear, and anyone stepping in mid-rise sends it back down.

signal opened_changed(open: bool)

const COLOR := Color("#5b4636")
const HEIGHT := 3.0
const SLIDE := 3.0
const OPEN_TIME := 0.4
const LAYERS := 1 | 64  # world and camera_block
const MASK_OCCUPANTS := 2 | 4  # hero and enemy bodies
const MASK_WORLD := 1  # PushableBlocks live on the world layer

var marker_id := ""
var mode := "all"
var sources: Array = []

var _open := false
var _closing := false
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


## The builder sets `position` (the cell's floor top) before the gate enters the tree.
func _ready() -> void:
	_home_y = position.y


## A puzzle source: anything with is_active() (and usually signal active_changed).
func add_source(src: Node) -> void:
	if src == null or sources.has(src):
		return
	sources.append(src)


## True while open or still rising (collision comes back only when the rise ends).
func is_open() -> bool:
	return _open


func _states() -> Array[bool]:
	var out: Array[bool] = []
	for s in sources:
		out.append(is_instance_valid(s) and s.has_method("is_active") and bool(s.call("is_active")))
	return out


func _physics_process(_delta: float) -> void:
	var want := PuzzleLogic.gate_open(mode, _states())
	if want and (not _open or _closing):
		_start_open()
	elif _closing and occupied():
		_start_open()  # someone stepped (or a block slid) in mid-rise: back down
	elif not want and _open and not _closing and not occupied():
		_start_close()


## True while a hero or enemy body, or a PushableBlock, overlaps the gate's cell.
func occupied() -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	var base := global_position - Vector3(0, position.y - _home_y, 0)
	q.transform = Transform3D(Basis.IDENTITY, base + Vector3(0, HEIGHT * 0.5, 0))
	q.collision_mask = MASK_OCCUPANTS
	q.collide_with_bodies = true
	q.collide_with_areas = false
	if not space.intersect_shape(q, 1).is_empty():
		return true
	q.collision_mask = MASK_WORLD
	q.exclude = [get_rid()]
	for r in space.intersect_shape(q, 8):
		if r.get("collider") is PushableBlock:
			return true
	return false


func _start_open() -> void:
	# A closing gate is still open (_open stays true while it rises), so reopening it is not a
	# state change and emits nothing.
	var was_open := _open
	_open = true
	_closing = false
	collision_layer = 0
	_slide(_home_y - SLIDE, Callable())
	if not was_open:
		opened_changed.emit(true)


## Rises with no collision; the collision returns in _finish_close if the cell is still clear.
func _start_close() -> void:
	_closing = true
	_slide(_home_y, _finish_close)


func _finish_close() -> void:
	if not _closing:
		return
	if occupied():
		_start_open()
		return
	_closing = false
	_open = false
	collision_layer = LAYERS
	opened_changed.emit(false)


func _slide(to_y: float, done: Callable) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "position:y", to_y, OPEN_TIME)
	if done.is_valid():
		_tween.tween_callback(done)
