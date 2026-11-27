class_name HiddenPlatform
extends Node3D
## Floor slabs over void cells, at height `h`, in group "hidden". With `trail` set they are
## always solid and drawn faint (alpha 0.35) until revealed; without it they are invisible and
## not solid. reveal(seconds) draws them fully and makes them solid. When the reveal ends with
## the hero standing on them, they stay solid up to GRACE more seconds (or until the hero steps
## off), so nobody drops through mid-crossing.
##
## `lantern: true` marks a Spirit Lantern route: it reveals like any hidden slab (the lantern
## and Teks's reveal both work) but the validator never lets the exit depend on it.
## `style: "waterfall"` also hangs an always-visible curtain of falling water over its cells:
## the way through shows only once revealed.

const COLOR := Color("#7fd1ff")
const GHOST_ALPHA := 0.35
const GRACE := 2.0
const LAYERS := 1 | 64

var marker_id := ""
var cells: Array[Vector2i] = []
var h := 0
var trail := false
var lantern := false
var style := ""

var _size := 2.0
var _reveal_t := 0.0
var _grace_t := 0.0
var _body: StaticBody3D = null
var _meshes: Array[MeshInstance3D] = []
var _ghost: StandardMaterial3D = null
var _shown_state := -1


func setup(l: LevelLayout, m: Dictionary, origin: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	h = int(m.get("h", 0))
	trail = bool(m.get("trail", false))
	lantern = bool(m.get("lantern", false))
	style = str(m.get("style", ""))
	_size = l.cell
	add_to_group("hidden")
	_ghost = StandardMaterial3D.new()
	_ghost.albedo_color = Color(COLOR, GHOST_ALPHA)
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_body = StaticBody3D.new()
	_body.name = "Slabs"
	_body.collision_layer = 0
	_body.collision_mask = 0
	add_child(_body)
	var box := BoxShape3D.new()
	box.size = Vector3(_size, Kit.FLOOR_THICKNESS, _size)
	var raw: Variant = m.get("cells", [])
	if raw is Array:
		for c in (raw as Array):
			if not (c is Array and (c as Array).size() == 2):
				continue
			var cell := Vector2i(int(c[0]), int(c[1]))
			cells.append(cell)
			var centre := l.world_pos(float(cell.x), float(cell.y), float(h)) - origin
			var cs := CollisionShape3D.new()
			cs.shape = box
			cs.position = centre + Vector3(0, -Kit.FLOOR_THICKNESS * 0.5, 0)
			_body.add_child(cs)
			var mi := LevelBuilder.box_mesh(
					Vector3(_size, Kit.FLOOR_THICKNESS, _size), cs.position, COLOR)
			add_child(mi)
			_meshes.append(mi)
			if style == "waterfall":
				var fall := MeshInstance3D.new()
				fall.name = "Waterfall"
				var qm := QuadMesh.new()
				qm.size = Vector2(_size, Kit.WALL_HEIGHT)
				fall.mesh = qm
				fall.position = centre + Vector3(0, Kit.WALL_HEIGHT * 0.5, 0)
				fall.rotation.y = deg_to_rad(float(m.get("facing", 0.0)))  # 0: the curtain spans X
				fall.material_override = Kit.water_material()
				fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(fall)
	_refresh()


func reveal(seconds: float) -> void:
	_reveal_t = maxf(_reveal_t, seconds)
	_grace_t = 0.0
	_refresh()


func is_revealed() -> bool:
	return _reveal_t > 0.0 or _grace_t > 0.0


func is_solid() -> bool:
	return trail or is_revealed()


func _physics_process(delta: float) -> void:
	if _reveal_t > 0.0:
		_reveal_t -= delta
		if _reveal_t <= 0.0:
			_reveal_t = 0.0
			_grace_t = GRACE if _hero_on() else 0.0
	elif _grace_t > 0.0:
		_grace_t -= delta
		if _grace_t <= 0.0 or not _hero_on():
			_grace_t = 0.0
	_refresh()


## The hero's feet are on one of the slabs.
func _hero_on() -> bool:
	var hero := Hero.current(get_tree())
	if hero == null:
		return false
	var p := hero.global_position
	var c := Vector2i(floori(p.x / _size), floori(p.z / _size))
	return cells.has(c) and absf(p.y - float(h)) < 0.4


## 0 = invisible, 1 = ghost, 2 = full; collision follows is_solid().
func _refresh() -> void:
	var state := 2 if is_revealed() else (1 if trail else 0)
	var solid := is_solid()
	if _body != null:
		var want := LAYERS if solid else 0
		if _body.collision_layer != want:
			_body.set_deferred("collision_layer", want)
	if state == _shown_state:
		return
	_shown_state = state
	for mi in _meshes:
		mi.visible = state != 0
		mi.material_override = Toon.material(COLOR) if state == 2 else _ghost
