class_name FogBank
extends Node3D
## A cloud lying over some cells (marker `fog_bank`: `cells`). Inside it the hero sees only `near`
## metres; the lit cairns are the way through. The level's own fog comes back outside.

const EASE := 1.4

var marker_id := ""
var near := 13.0

var _cells: Dictionary = {}
var _size := 2.0
var _env: Environment = null
var _clear := Vector2.ZERO
var _k := 0.0


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	near = float(m.get("near", 13.0))
	_size = l.cell
	add_to_group("fog_bank")
	for c in LayoutValidator.marker_cells(m):
		_cells[c] = true


func thickness() -> float:
	return _k


func _process(delta: float) -> void:
	if _env == null:
		var lv := get_tree().get_first_node_in_group("level")
		for n in lv.get_children() if lv != null else []:
			if n is WorldEnvironment:
				_env = (n as WorldEnvironment).environment
				_clear = Vector2(_env.fog_depth_begin, _env.fog_depth_end)
		if _env == null:
			return
	var hero := Hero.current(get_tree())
	var inside := false
	if hero != null:
		inside = _cells.has(Vector2i(floori(hero.global_position.x / _size), floori(hero.global_position.z / _size)))
	var was := _k
	_k = move_toward(_k, 1.0 if inside else 0.0, delta / EASE)
	if _k == was:
		return
	_env.fog_depth_begin = lerpf(_clear.x, 2.0, _k)
	_env.fog_depth_end = lerpf(_clear.y, near, _k)
