class_name RootBridge
extends Node3D
## Roots that grow over a gap (marker `root_bridge`: `cells` over a pit or water, `h`, `dir`,
## `mode`) once the sources linked to it are on. It grows cell by cell and stays.

const STEP := 0.28
const TIP := Color("#9fd06a")

static var _meshes: Dictionary = {}

var marker_id := ""
var mode := "all"
var sources: Array = []

var _grown := false
var _parts: Array[Node3D] = []
var _body: StaticBody3D = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	mode = "any" if str(m.get("mode", "all")) == "any" else "all"
	add_to_group("root_bridge")
	var h := float(int(m.get("h", 0)))
	var along_x := str(m.get("dir", "n")) in ["e", "w"]
	_body = StaticBody3D.new()
	_body.collision_layer = 1 | 64
	_body.collision_mask = 0
	add_child(_body)
	var box := BoxShape3D.new()
	box.size = Vector3(l.cell, Kit.BRIDGE_THICKNESS, l.cell)
	var i := 0
	for c in LayoutValidator.marker_cells(m):
		var at := l.world_pos(c.x, c.y, h) - pos
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = at - Vector3(0, Kit.BRIDGE_THICKNESS * 0.5, 0)
		cs.disabled = true
		_body.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = _cell_mesh(i % 3)
		mi.position = at
		mi.rotation.y = 0.0 if along_x else PI * 0.5
		mi.visible = false
		add_child(mi)
		_parts.append(mi)
		i += 1
	# Two stubs of root wait at the near bank, so the gap already says what belongs there.
	if not _parts.is_empty():
		var pen := MeshPen.new()
		for s: float in [-1.0, 1.0]:
			pen.tube([Vector3(-1.3, -0.5, 0.6 * s), Vector3(-0.95, 0.05, 0.55 * s), Vector3(-0.55, 0.28, 0.4 * s)], 0.16, 0.05, 5, WoodLook.BARK_PALE)
			pen.box(Vector3(-0.53, 0.3, 0.4 * s), Vector3(0.12, 0.12, 0.12), TIP)
		var stub := MeshInstance3D.new()
		stub.mesh = pen.commit(Flora.material(Color.WHITE, 0.25))
		stub.position = _parts[0].position
		stub.rotation.y = {"e": 0.0, "n": PI * 0.5, "w": PI, "s": -PI * 0.5}.get(str(m.get("dir", "n")), 0.0)
		add_child(stub)


## One cell of woven roots, running along X.
static func _cell_mesh(kind: int) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + kind
	for i in 6:
		var z := -0.82 + 0.33 * float(i)
		var w := 0.14 * (1.0 if (i + kind) % 2 else -1.0)
		pen.tube([Vector3(-1.05, -0.13, z), Vector3(-0.35, -0.1 + absf(w) * 0.3, z + w), Vector3(0.35, -0.12, z - w), Vector3(1.05, -0.13, z)],
				0.17, 0.17, 5, [WoodLook.BARK, WoodLook.BARK_PALE, WoodLook.BARK_DARK][i % 3])
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(-1.05, 0.05, 0.98 * s), Vector3(0, 0.34, 1.02 * s), Vector3(1.05, 0.05, 0.98 * s)], 0.09, 0.09, 4, WoodLook.BARK)
		for i in 3:
			pen.leaf(Vector3(-0.6 + 0.6 * float(i), 0.24, 1.0 * s), rng.randf() * TAU, 0.3, 0.13, 0.12, 0.08, Color("#7ab850"), 1, 0.7)
	for i in 3:
		pen.tube([Vector3(rng.randf_range(-0.8, 0.8), -0.2, rng.randf_range(-0.7, 0.7)), Vector3(rng.randf_range(-0.8, 0.8), -1.4 - rng.randf(), rng.randf_range(-0.7, 0.7))],
				0.07, 0.02, 3, WoodLook.BARK_DARK, 0.0, 0.6)
	_meshes[kind] = pen.commit(Flora.material(Color.WHITE, 0.06))
	return _meshes[kind]


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)


func is_open() -> bool:
	return _grown


func grow_time() -> float:
	return STEP * float(_parts.size())


func _physics_process(_delta: float) -> void:
	if _grown:
		return
	var states: Array[bool] = []
	for s in sources:
		states.append(is_instance_valid(s) and bool(s.call("is_active")))
	if PuzzleLogic.gate_open(mode, states):
		grow()


func grow() -> void:
	if _grown:
		return
	_grown = true
	Audio.sfx_at("root_grow", global_position, 1.0, 4.0)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in _parts.size():
		tw.tween_callback(_start_cell.bind(i))
		tw.tween_interval(STEP)
	tw.tween_callback(func() -> void: Audio.sfx_at("land", global_position, 0.7, 1.0))


func _start_cell(i: int) -> void:
	var p := _parts[i]
	p.visible = true
	p.scale = Vector3(0.1, 0.2, 0.3)
	create_tween().tween_property(p, "scale", Vector3.ONE, STEP * 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	(_body.get_child(i) as CollisionShape3D).set_deferred("disabled", false)
	if i % 2 == 0:
		Audio.sfx_at("creak", global_position + p.position, 1.2, -4.0)
