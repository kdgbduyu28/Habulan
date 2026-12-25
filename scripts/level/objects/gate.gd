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
## A bridge-style gate sinks this far below its cell while closed.
const BRIDGE_SINK := 0.8
const BARS_MODEL := "dungeon/wall_gated.gltf.glb"

var marker_id := ""
var mode := "all"
var sources: Array = []
## Save flag that opens it at load (a replay shortcut), from the marker's `flag`.
var flag := ""
## Item that unlocks it (`requires_item`, e.g. "shrine_key"); Level opens it once owned.
var requires_item := ""
## Gate style: "wall" (drops into the floor) or "bridge" (a bridge section that rises from
## the water when open instead of dropping, so the open state is walkable).
var style := "wall"

var _open := false
var _closing := false
var _size := 2.0
var _home_y := 0.0
var _tween: Tween = null
var _probe := BoxShape3D.new()
## "" follows the sources; "open" holds it open (a flag, a key, an encounter at rest, a heavy
## lever); "closed" holds it shut (an encounter in progress).
var _force := ""
var _lock_area: LockArea = null
var _padlock: MeshInstance3D = null


## The interact volume of a locked gate: it only shows the "Needs the ..." prompt, greyed.
class LockArea extends Area3D:
	var gate: Gate = null

	func prompt() -> String:
		return gate.lock_prompt() if gate != null else "Locked"

	func prompt_enabled() -> bool:
		return false


func setup(m: Dictionary, size: float) -> void:
	marker_id = str(m.get("id", ""))
	mode = "any" if str(m.get("mode", "all")) == "any" else "all"
	flag = str(m.get("flag", ""))
	requires_item = str(m.get("requires_item", ""))
	style = "bridge" if str(m.get("style", "wall")) == "bridge" else "wall"
	_size = size
	collision_layer = LAYERS
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if style == "bridge":
		# A plank section: solid (a floor slab) only while open.
		collision_layer = 0
		box.size = Vector3(size, Kit.BRIDGE_THICKNESS, size)
		cs.position = Vector3(0, -Kit.BRIDGE_THICKNESS * 0.5, 0)
		cs.shape = box
		add_child(cs)
		add_child(LevelBuilder.box_mesh(Vector3(size * 0.92, Kit.BRIDGE_THICKNESS, size * 0.92),
				Vector3(0, -Kit.BRIDGE_THICKNESS * 0.5, 0), Kit.color("bridge")))
	else:
		box.size = Vector3(size, HEIGHT, size)
		cs.shape = box
		cs.position = Vector3(0, HEIGHT * 0.5, 0)
		add_child(cs)
		_add_bars(size)
	_probe.size = Vector3(size * 0.98, HEIGHT - 0.4, size * 0.98)


## A wall gate's look: KayKit gated-wall panels on its four sides (bars from any approach), or
## the placeholder block when the model is missing. They move with the gate.
func _add_bars(size: float) -> void:
	var panel := Kit.model_mesh(BARS_MODEL)
	if panel == null:
		add_child(LevelBuilder.box_mesh(Vector3(size * 0.98, HEIGHT, size * 0.98), Vector3(0, HEIGHT * 0.5, 0), COLOR))
		return
	var ab := panel.get_aabb()
	var scale_v := Vector3(size * 0.98 / maxf(ab.size.x, 0.01), HEIGHT / maxf(ab.size.y, 0.01), 0.4 / maxf(ab.size.z, 0.01))
	var mm := MultiMesh.new()  # one draw for all four
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = panel
	mm.instance_count = 4
	for i in 4:
		var yaw := PI * 0.5 * float(i)
		var out := Vector3(sin(yaw), 0.0, cos(yaw))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale_v), out * (size * 0.5 - 0.2)))
	var bars := MultiMeshInstance3D.new()
	bars.name = "Bars"
	bars.multimesh = mm
	add_child(bars)


## The builder sets `position` (the cell's floor top) before the gate enters the tree.
func _ready() -> void:
	_home_y = position.y
	if style == "bridge" and not _open:
		position.y = _home_y - BRIDGE_SINK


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


## Holds the gate open from now on whatever its sources say. `snap` skips the slide (a gate
## that starts open at load).
func hold_open(snap := false) -> void:
	_force = "open"
	if snap and is_inside_tree():
		if _tween != null:
			_tween.kill()
		var was_open := _open
		_open = true
		_closing = false
		collision_layer = LAYERS if style == "bridge" else 0
		position.y = _home_y if style == "bridge" else _home_y - SLIDE
		if not was_open:
			opened_changed.emit(true)


## Holds it shut (it still waits for its cell to be clear before the collision returns).
func hold_closed() -> void:
	_force = "closed"


## Back to following its sources.
func release_hold() -> void:
	_force = ""


func held() -> String:
	return _force


## A `requires_item` gate shows a padlock and the prompt "Needs the <item>" until unlocked.
func set_locked(on: bool) -> void:
	if on and _lock_area == null:
		_lock_area = LockArea.new()
		_lock_area.name = "Lock"
		_lock_area.gate = self
		_lock_area.collision_layer = 32
		_lock_area.collision_mask = 0
		_lock_area.monitoring = false
		_lock_area.add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = _size * 0.8
		cs.shape = sph
		cs.position = Vector3(0, 1.0, 0)
		_lock_area.add_child(cs)
		add_child(_lock_area)
		_padlock = LevelBuilder.box_mesh(Vector3(0.4, 0.45, 0.12), Vector3(0, 1.5, _size * 0.5 + 0.02), Color("#e0a526"))
		add_child(_padlock)
	elif not on and _lock_area != null:
		_lock_area.queue_free()
		_lock_area = null
		if _padlock != null:
			_padlock.queue_free()
			_padlock = null


func is_locked() -> bool:
	return _lock_area != null


func lock_prompt() -> String:
	return "Needs the %s" % requires_item.replace("_", " ")


func _physics_process(_delta: float) -> void:
	# A padlocked gate stays shut whatever its links say until its item is owned.
	var want := _force == "open" or (_force != "closed" and not is_locked() and PuzzleLogic.gate_open(mode, _states()))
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
	if style == "bridge":
		base += Vector3(0, 0.1, 0)  # someone standing on the planks counts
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
	if style == "bridge":
		collision_layer = LAYERS  # the planks rise into place, walkable at once
		_slide(_home_y, Callable())
	else:
		collision_layer = 0
		_slide(_home_y - SLIDE, Callable())
	if not was_open:
		Audio.sfx("gate", 0.8)
		opened_changed.emit(true)


## Rises with no collision; the collision returns in _finish_close if the cell is still clear.
func _start_close() -> void:
	_closing = true
	Audio.sfx("gate", 0.8)
	if style == "bridge":
		collision_layer = 0
		_slide(_home_y - BRIDGE_SINK, _finish_close)
		return
	_slide(_home_y, _finish_close)


func _finish_close() -> void:
	if not _closing:
		return
	if occupied():
		_start_open()
		return
	_closing = false
	_open = false
	collision_layer = 0 if style == "bridge" else LAYERS
	opened_changed.emit(false)


func _slide(to_y: float, done: Callable) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "position:y", to_y, OPEN_TIME)
	if done.is_valid():
		_tween.tween_callback(done)
