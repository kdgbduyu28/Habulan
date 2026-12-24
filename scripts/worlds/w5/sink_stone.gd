class_name SinkStone
extends CrumbleSlab
## A stone of the White Lady's island (marker `sink_stone`: `cells`, `h`): it goes down when she says
## so, ringed with light for WARN seconds first, and comes up again when the arena is put in order.
## The middle of the island never moves, and only it counts as safe ground to be put back on (the
## grid has water under these).

const WARN := 1.4

var _warn_t := -1.0
var _rims: Node3D = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	var mine := m.duplicate()
	mine["boss"] = true
	super.setup(l, mine, pos)
	remove_from_group("crumble")
	add_to_group("sink_stone")
	for mi in _rock.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = Flood._paving()
	_rims = Node3D.new()
	add_child(_rims)
	for c in LayoutValidator.marker_cells(m):
		var tile := LevelBuilder.box_mesh(Vector3(_size * 0.94, 0.02, _size * 0.94), l.world_pos(c.x, c.y, _h) - pos + Vector3.UP * 0.07, Color.WHITE)
		tile.material_override = Flood._flat(Color("#8ff2ff"), 0.45)
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rims.add_child(tile)
	_rims.visible = false


## Lights up, then sinks.
func warn() -> void:
	if phase == SOLID and _warn_t < 0.0:
		_warn_t = WARN


func restore() -> void:
	super.restore()
	_warn_t = -1.0
	_rims.visible = false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _warn_t >= 0.0:
		_warn_t -= delta
		_rims.visible = fmod(_warn_t, 0.35) < 0.24
		if _warn_t < 0.0:
			_rims.visible = false
			fall()
