class_name Ferry
extends Node3D
## A flat bangka on a rope between two landings (marker `ferry`: `at`, `to` [col, row], optional
## `via` cells to pass and `needs`, what it says until everything linked to it is on). Ride it from
## either side; if it lies at the other, it comes when called. `target` counts one `interact` goal
## the first time it carries the hero.

const SPEED := 7.0
const LOW := 0.25  ## how far the deck lies under the landings

var marker_id := ""
var needs := ""
var target := ""
var sources: Array = []

var _path: PackedVector3Array = PackedVector3Array()
var _length := 0.0
var _at_far := false
var _moving := false
var _told := false
var _boat: Node3D = null
var _stops: Array[FerryStop] = []


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	needs = str(m.get("needs", "The ferry is broken"))
	target = str(m.get("target", ""))
	add_to_group("ferry")
	var cells: Array[Vector2i] = [LayoutValidator.cell_of(m)]
	for c in m.get("via", []):
		cells.append(Vector2i(int(c[0]), int(c[1])))
	cells.append(LayoutValidator.to_cell(m))
	for c in cells:
		var h := l.world_pos(c.x, c.y, 0.0)
		h.y = float(LevelBuilder.floor_height(l.cell_at(cells[0].x, cells[0].y)))
		_path.append(h)
	_path[-1].y = float(LevelBuilder.floor_height(l.cell_at(cells[-1].x, cells[-1].y)))
	for i in range(1, _path.size()):
		_length += _path[i - 1].distance_to(_path[i])
	for i in 2:
		var stop := FerryStop.new()
		stop.setup(self, i == 1)
		add_child(stop)
		stop.position = _path[-1 if i == 1 else 0] - pos
		_stops.append(stop)
	_boat = Node3D.new()
	_boat.top_level = true
	add_child(_boat)
	var pen := MeshPen.new()
	var wood := Color("#8a5f3c")
	pen.box(Vector3(0, -0.08, 0), Vector3(1.5, 0.16, 3.0), wood)
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.8, 0.08, 0), Vector3(0.12, 0.34, 3.2), Color("#3f7f95"))
		pen.box(Vector3(0, 0.0, s * 1.6), Vector3(1.5, 0.34, 0.14), Color("#d97a4a"))
		pen.tube([Vector3(s * 1.7, -0.2, -1.5), Vector3(s * 1.75, -0.22, 0), Vector3(s * 1.7, -0.2, 1.5)], 0.09, 0.09, 5, Color("#d8c48a"))
		pen.tube([Vector3(0, 0.1, s), Vector3(s * 1.7, -0.1, s)], 0.05, 0.05, 4, Color("#d8c48a"))
	pen.box(Vector3(0.6, 0.8, 1.35), Vector3(0.08, 1.7, 0.08), Color("#5a4636"))
	pen.box(Vector3(0.6, 1.5, 1.2), Vector3(0.24, 0.3, 0.24), Color("#ffce6a"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.25))
	_boat.add_child(mi)


func _ready() -> void:
	_put(0.0)


## The point `t` (0..1) of the way over.
func point(t: float) -> Vector3:
	var left := clampf(t, 0.0, 1.0) * _length
	for i in range(1, _path.size()):
		var d := _path[i - 1].distance_to(_path[i])
		if left <= d or i == _path.size() - 1:
			return _path[i - 1].lerp(_path[i], clampf(left / maxf(d, 0.01), 0.0, 1.0))
		left -= d
	return _path[0]


## The boat rides at `t`, but never up on a landing: it stops a boat's half-length short.
func _put(t: float) -> void:
	var edge := minf(0.45, 2.1 / maxf(_length, 0.1))
	var k := clampf(t, edge, 1.0 - edge)
	var p := point(k)
	var way := point(minf(1.0, k + 0.02)) - point(maxf(0.0, k - 0.02))
	p.y = minf(_path[0].y, _path[-1].y) - LOW
	_boat.global_position = p
	if way.length() > 0.01:
		_boat.rotation.y = atan2(-way.x, -way.z)


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)


func ready_to_sail() -> bool:
	for s in sources:
		if not (is_instance_valid(s) and bool(s.call("is_active"))):
			return false
	return true


func prompt_at(far: bool) -> String:
	if not ready_to_sail():
		return needs
	if _moving:
		return "It is on its way"
	return "Ride the ferry" if far == _at_far else "Call the ferry"


func use(hero: Hero, far: bool) -> void:
	if _moving or not ready_to_sail():
		return
	var time := maxf(0.8, _length / SPEED)
	if far != _at_far:
		_moving = true
		var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_method(_put, 1.0 if _at_far else 0.0, 1.0 if far else 0.0, time * 0.5)
		tw.tween_callback(func() -> void:
			_at_far = far
			_moving = false)
		Audio.sfx_at("echo_bell", global_position, 1.3, -6.0)
		return
	var start := hero.global_position
	var land := _path[0] if far else _path[-1]
	var move := func(t: float) -> Vector3:
		var k := 1.0 - t if far else t
		_put(k)
		var p := point(k)
		p.y = minf(_path[0].y, _path[-1].y) - LOW + 0.03
		p = start.lerp(p, clampf(t * _length / 1.8, 0.0, 1.0))
		return p.lerp(land + Vector3.UP * 0.05, clampf((t - 1.0) * _length / 1.8 + 1.0, 0.0, 1.0))
	if not hero.traversal.start_ride(move, time, land):
		return
	_moving = true
	Audio.sfx_at("splash", start, 0.8)
	get_tree().create_timer(time + 0.05, true, true).timeout.connect(func() -> void:
		_at_far = not far
		_moving = false)
	if target != "" and not _told:
		_told = true
		var lv := get_tree().get_first_node_in_group("level") as Level
		if lv != null:
			lv.quest_interact(target)
