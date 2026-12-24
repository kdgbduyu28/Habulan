class_name SwingBridge
extends Node3D
## A plank bridge on a stone pivot (marker `swing_bridge`: `cells` over a void or water, `dir`,
## `h`). It hangs turned aside until its linked sources are on, then swings into place for good.

const TURN_TIME := 2.0

var marker_id := ""
var mode := "all"
var sources: Array = []

var _open := false
var _deck: Node3D = null
var _body: StaticBody3D = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	mode = "any" if str(m.get("mode", "all")) == "any" else "all"
	add_to_group("swing_bridge")
	var cells := LayoutValidator.marker_cells(m)
	var h := float(int(m.get("h", 0)))
	var mid := Vector3.ZERO
	for c in cells:
		mid += l.world_pos(c.x, c.y, h)
	mid /= maxf(1.0, float(cells.size()))
	_deck = Node3D.new()
	_deck.position = mid - pos
	_deck.rotation.y = PI * 0.5
	add_child(_deck)
	_body = StaticBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.position = mid - pos
	add_child(_body)
	var along_x := str(m.get("dir", "n")) in ["e", "w"]
	var pen := MeshPen.new()
	var box := BoxShape3D.new()
	box.size = Vector3(l.cell, Kit.BRIDGE_THICKNESS, l.cell)
	for c in cells:
		var at := l.world_pos(c.x, c.y, h) - mid
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = at - Vector3(0, Kit.BRIDGE_THICKNESS * 0.5, 0)
		_body.add_child(cs)
		for i in 4:
			var off := -0.75 + 0.5 * float(i)
			var dims := Vector3(0.44, 0.14, l.cell * 0.94) if along_x else Vector3(l.cell * 0.94, 0.14, 0.44)
			pen.box(at + (Vector3(off, -0.08, 0) if along_x else Vector3(0, -0.08, off)), dims, Color("#8a6442").darkened(0.08 * float(i % 2)))
		for s: float in [-1.0, 1.0]:
			var side := Vector3(0, 0, s * 0.9) if along_x else Vector3(s * 0.9, 0, 0)
			var run := Vector3(1.0, 0, 0) if along_x else Vector3(0, 0, 1.0)
			pen.box(at + side + Vector3(0, 0.4, 0), Vector3(0.12, 0.95, 0.12), Color("#5b4028"))
			pen.tube([at + side - run + Vector3(0, 0.78, 0), at + side + Vector3(0, 0.62, 0), at + side + run + Vector3(0, 0.78, 0)], 0.045, 0.045, 4, Color("#d8b77a"))
	pen.box(Vector3(0, -3.2, 0), Vector3(1.1, 6.2, 1.1), Color("#6f7078"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	_deck.add_child(mi)


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)


func is_open() -> bool:
	return _open


func _physics_process(_delta: float) -> void:
	if _open:
		return
	var states: Array[bool] = []
	for s in sources:
		states.append(is_instance_valid(s) and bool(s.call("is_active")))
	if PuzzleLogic.gate_open(mode, states):
		swing()


## Solid as soon as it starts: the deck arrives before anyone could walk off its near end.
func swing() -> void:
	if _open:
		return
	_open = true
	Audio.sfx_at("ratchet", global_position, 0.8, 3.0)
	Audio.sfx_at("creak", global_position, 0.7, 3.0)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_deck, "rotation:y", 0.0, TURN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_body.collision_layer = 1 | 64
		Audio.sfx_at("land", global_position, 0.6, 2.0))
