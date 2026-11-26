class_name Barrier
extends StaticBody3D
## Breakable wall on its cell. Wood breaks on a heavy melee hit from a hero whose puzzle
## `breaks` lists wood, or on a spark or gust; cracked stone only on a heavy melee hit from a
## hero whose `breaks` lists cracked. Breaking hides it and drops its collision. It is a puzzle
## source, active once broken. The Hurtbox sticks out past the wall so shots clipped at its
## face still reach it.

signal active_changed(on: bool)

const COLORS := {"wood": "#7a5230", "cracked": "#6e6e6e"}
const HEIGHT := 3.0
const LAYERS := 1 | 64

var marker_id := ""
var material_kind := "wood"

var _broken := false
var _hurtbox: Hurtbox = null
var _mesh: MeshInstance3D = null


func setup(m: Dictionary, size: float) -> void:
	marker_id = str(m.get("id", ""))
	material_kind = "cracked" if str(m.get("material", "wood")) == "cracked" else "wood"
	collision_layer = LAYERS
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, HEIGHT, size)
	cs.shape = box
	cs.position = Vector3(0, HEIGHT * 0.5, 0)
	add_child(cs)
	_mesh = LevelBuilder.box_mesh(Vector3(size, HEIGHT, size), Vector3(0, HEIGHT * 0.5, 0), Color(str(COLORS[material_kind])))
	add_child(_mesh)
	_hurtbox = LevelBuilder.make_hurtbox(self, Vector3(size + 0.6, HEIGHT, size + 0.6), Vector3(0, HEIGHT * 0.5, 0))
	add_child(_hurtbox)


func is_active() -> bool:
	return _broken


func is_broken() -> bool:
	return _broken


## Whether `info` breaks this barrier. `hero` is the attacking hero (may be null).
func breaks_on(info: HitInfo, hero: Hero) -> bool:
	if info == null:
		return false
	var heavy_melee := info.heavy and info.source == "melee"
	if material_kind == "wood":
		if info.element == "spark" or info.element == "gust":
			return true
		return heavy_melee and hero != null and hero.puzzle_can("breaks", "wood")
	return heavy_melee and hero != null and hero.puzzle_can("breaks", "cracked")


func take_hit(info: HitInfo) -> void:
	if _broken or not breaks_on(info, Hero.current(get_tree())):
		return
	_broken = true
	if _mesh != null:
		_mesh.visible = false
	set_deferred("collision_layer", 0)
	if _hurtbox != null:
		_hurtbox.set_deferred("collision_layer", 0)
		_hurtbox.set_deferred("monitorable", false)
	active_changed.emit(true)
