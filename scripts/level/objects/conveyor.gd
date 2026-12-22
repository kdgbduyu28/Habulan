class_name Conveyor
extends Node3D
## A workshop belt (marker `conveyor`: `cells`, `dir`, `speed` m/s): drags the hero along while
## they stand on it. Always slower than a run, so anyone can walk against it.

const MAX_SPEED := 4.0
const DIRS := {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}

var marker_id := ""
var push := Vector3.ZERO

var _cells: Dictionary = {}
var _size := 2.0
var _slats: Array[MeshInstance3D] = []
var _t := 0.0


## `pos` is where the builder will put this node (the marker's own cell).
func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	_size = l.cell
	var dir: Vector3 = DIRS.get(str(m.get("dir", "n")), Vector3(0, 0, -1))
	push = dir * minf(float(m.get("speed", 2.5)), MAX_SPEED)
	add_to_group("conveyor")
	var turn := Basis(Vector3.UP, atan2(dir.x, dir.z))
	for c in LayoutValidator.marker_cells(m):
		var y := float(LevelBuilder.floor_height(l.cell_at(c.x, c.y)))
		_cells[c] = y
		var pen := MeshPen.new()
		pen.box(Vector3(0, 0.06, 0), Vector3(_size * 0.84, 0.05, _size), Color("#3a3230"))
		for s: float in [-1.0, 1.0]:
			pen.box(Vector3(s * _size * 0.46, 0.1, 0), Vector3(0.14, 0.16, _size), Color("#a3763c"))
		var bed := MeshInstance3D.new()
		bed.mesh = pen.commit(Flora.material(Color.WHITE))
		bed.transform = Transform3D(turn, l.world_pos(c.x, c.y, y) - pos)
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bed)
		var arrows := MeshPen.new()
		for i in 2:  # chevrons that run with the belt
			for s: float in [-1.0, 1.0]:
				arrows.box(Vector3(s * 0.2, 0.1, -0.5 + float(i)), Vector3(0.55, 0.02, 0.14), Color("#ffb347"), Basis(Vector3.UP, s * 0.7))
		var slat := MeshInstance3D.new()
		slat.mesh = arrows.commit(Flora.material(Color.WHITE, 0.4))
		slat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.add_child(slat)
		_slats.append(slat)


func _physics_process(delta: float) -> void:
	_t = fposmod(_t + push.length() * delta, 1.0)
	for s in _slats:
		s.position.z = _t - 0.5
	var hero := Hero.current(get_tree())
	if hero != null and holds(hero.global_position):
		hero.drift = push


func holds(p: Vector3) -> bool:
	var c := Vector2i(floori(p.x / _size), floori(p.z / _size))
	return _cells.has(c) and absf(p.y - float(_cells[c])) < 0.3
