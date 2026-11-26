class_name Trail
extends Node3D
## Decoration: a glowing wisp over each of `points` ([[col, row], ...]) that bobs 0.2 m.
## Always visible; marks a hidden path. Optional `h` sets the path height (default: each cell's
## floor height, 0 over void).

const COLOR := Color("#9fe8ff")
const LIFT := 0.8
const BOB := 0.2

var marker_id := ""

var _wisps: Array[MeshInstance3D] = []
var _base_y: Array[float] = []
var _t := 0.0


func setup(l: LevelLayout, m: Dictionary, origin: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	var raw: Variant = m.get("points", [])
	if not raw is Array:
		return
	var i := 0
	for p in (raw as Array):
		if not (p is Array and (p as Array).size() == 2):
			continue
		var col := int(p[0])
		var row := int(p[1])
		var y := float(m.get("h", LevelBuilder.floor_height(l.cell_at(col, row))))
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		mi.mesh = sm
		mi.material_override = Toon.material(COLOR, false, COLOR)
		mi.position = l.world_pos(float(col), float(row), y) - origin + Vector3(0, LIFT, 0)
		add_child(mi)
		_wisps.append(mi)
		_base_y.append(mi.position.y + 0.1 * float(i % 3))
		i += 1


func _process(delta: float) -> void:
	_t += delta
	for i in _wisps.size():
		_wisps[i].position.y = _base_y[i] + sin(_t * 2.0 + float(i) * 0.7) * BOB * 0.5
