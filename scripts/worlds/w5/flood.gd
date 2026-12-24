class_name Flood
extends Node3D
## Deep water standing over a sunken floor (marker `flood`: `cells`, `h` the floor under it). It
## sinks away for good once every linked source is on; until then stepping in is a fall into water.
## The grid has water there, a step below its banks.

const DEPTH := 0.72  ## of water over the floor
const DRAIN_TIME := 2.6
const WATER_ALPHA := 0.86

var marker_id := ""
var sources: Array = []

var _cells: Dictionary = {}
var _size := 2.0
var _h := 0.0
var _drained := false
var _sheet: Node3D = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	_size = l.cell
	_h = float(int(m.get("h", 0)))
	add_to_group("flood")
	var mood := Moods.of(l)
	var body := StaticBody3D.new()
	body.collision_layer = 1 | 64
	body.collision_mask = 0
	add_child(body)
	_sheet = Node3D.new()
	add_child(_sheet)
	var box := BoxShape3D.new()
	box.size = Vector3(_size, Kit.FLOOR_THICKNESS, _size)
	var pave := MeshPen.new()
	var water := MeshPen.new()
	var foam := MeshPen.new()
	var stone := Color("#5f7684")
	for c in LayoutValidator.marker_cells(m):
		_cells[c] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	for c: Vector2i in _cells:
		var at := l.world_pos(c.x, c.y, _h) - pos
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = at - Vector3(0, Kit.FLOOR_THICKNESS * 0.5, 0)
		body.add_child(cs)
		for i in 4:
			var o := Vector3(-0.5 + float(i % 2), -0.2 - rng.randf() * 0.03, -0.5 + float(i / 2))
			pave.box(at + o, Vector3(0.95, 0.4, 0.95), stone.lerp(Color("#3f5a5c"), rng.randf()))
		if rng.randf() < 0.3:  # what the water left behind
			pave.box(at + Vector3(rng.randf_range(-0.6, 0.6), 0.03, rng.randf_range(-0.6, 0.6)), Vector3(0.5, 0.04, 0.14), Color("#3f7a5a"), Basis(Vector3.UP, rng.randf() * PI))
		var s := _size * 0.5
		var top := at + Vector3(0, DEPTH, 0)
		water.quad(top + Vector3(-s, 0, -s), top + Vector3(s, 0, -s), top + Vector3(s, 0, s), top + Vector3(-s, 0, s), Vector3.UP, Color.WHITE)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if _cells.has(c + d):
				continue
			var edge := Vector3(d.x, 0, d.y) * (s - 0.07)
			foam.box(top + edge + Vector3(0, 0.02, 0), Vector3(0.14 if d.x != 0 else _size, 0.03, 0.14 if d.y != 0 else _size), Color.WHITE)
		if (c.x + c.y) % 3 == 0:  # slow ripples, so it reads as water from any side
			foam.box(top + Vector3(rng.randf_range(-0.5, 0.5), 0.02, rng.randf_range(-0.5, 0.5)), Vector3(0.9, 0.02, 0.06), Color.WHITE)
	_mesh(self, pave, _paving())
	_mesh(_sheet, water, _flat(Moods.color(mood, "shallow").lerp(Moods.color(mood, "deep"), 0.35), WATER_ALPHA))
	_mesh(_sheet, foam, _flat(Moods.color(mood, "foam"), 0.7))


static func _mesh(parent: Node3D, pen: MeshPen, mat: Material) -> void:
	if pen.size() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Vertex-coloured like the plants, but it doesn't dissolve near the camera: for things underfoot.
static func _paving() -> ShaderMaterial:
	var m := Flora.material(Color.WHITE).duplicate() as ShaderMaterial
	m.set_shader_parameter("fade_near", -2.0)
	m.set_shader_parameter("fade_far", -1.0)
	return m


static func _flat(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c, alpha)
	return m


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)


func is_drained() -> bool:
	return _drained


func covers(p: Vector3) -> bool:
	return not _drained and _cells.has(Vector2i(floori(p.x / _size), floori(p.z / _size))) \
			and p.y < _h + DEPTH - 0.02 and p.y > _h - 1.0


func drain() -> void:
	if _drained:
		return
	_drained = true
	Audio.sfx_at("drain", global_position, 0.8, 5.0)
	var tw := create_tween()
	tw.tween_property(_sheet, "position:y", -DEPTH - 0.25, DRAIN_TIME).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _sheet.visible = false)


func _physics_process(_delta: float) -> void:
	if _drained:
		set_physics_process(false)
		return
	_sheet.position.y = 0.03 * sin(Time.get_ticks_msec() * 0.0012)
	var states: Array[bool] = []
	for s in sources:
		states.append(is_instance_valid(s) and bool(s.call("is_active")))
	if not states.is_empty() and PuzzleLogic.gate_open("all", states):
		drain()
		return
	var hero := Hero.current(get_tree())
	if hero != null and hero.state != Hero.State.RIDE and covers(hero.global_position):
		var lv := get_tree().get_first_node_in_group("level") as Level
		if lv != null:
			Audio.sfx_at("splash", hero.global_position)
			lv._on_water(hero)
