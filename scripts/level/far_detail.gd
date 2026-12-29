class_name FarDetail
extends Node
## Spares a phone the drawing nobody can see, on the "low" quality profile only:
##   - far off, the ink outline is thinner than a pixel, yet costs as much as the thing itself:
##     past OUTLINE_FAR it is left out;
##   - loose pieces (creatures, objects) that would be a speck, or that stand where the fog has
##     swallowed everything, are not drawn; small ones throw no shadow.
## It speaks to the renderer, not to the nodes: a script that sets a material (a wind-up flash, a
## ghost) neither sees this nor is undone by it.

const OUTLINE_FAR := 20.0
## Coming back it is put on a little sooner, so a creature pacing the line doesn't flicker.
const OUTLINE_BACK := 18.5
## Smallest size over distance worth drawing: under 2 pixels of a 720-line screen.
const SPECK := 0.003
## The least distance anything is drawn to, however small.
const SPECK_NEAR := 14.0
const SHADOW_SIZE := 0.3
## Pieces looked at each frame, so that no frame pays for all of them.
const BATCH := 24

var on := false
var _level: Node3D = null
var _fog_end := 0.0
## [{node, moves, box, bare}]: `bare` is the piece's outline being left out now.
var _pieces: Array[Dictionary] = []
var _known: Dictionary = {}
var _next := 0


func setup(level: Node3D) -> void:
	name = "FarDetail"
	_level = level


func _ready() -> void:
	var layout: LevelLayout = _level.layout
	_fog_end = float(Moods.of(layout).get("fog_end", 0.0)) if layout != null else 0.0
	for n in _level.find_children("*", "GeometryInstance3D", true, false):
		_take(n)
	Display.profile_changed.connect(_on_profile)
	_on_profile(Display.profile())


func _exit_tree() -> void:
	if Display.profile_changed.is_connected(_on_profile):
		Display.profile_changed.disconnect(_on_profile)


## A creature that joined the level after it was built.
func adopt(root: Node) -> void:
	if not is_inside_tree():
		return
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var p := _take(n)
		if on and not p.is_empty():
			_limit(p, true)


func piece_count() -> int:
	return _pieces.size()


func is_bare(n: GeometryInstance3D) -> bool:
	return _known.has(n.get_instance_id()) and bool(_known[n.get_instance_id()].bare)


func _take(n: GeometryInstance3D) -> Dictionary:
	if _known.has(n.get_instance_id()) or not (n is MeshInstance3D or n is MultiMeshInstance3D):
		return {}
	var world: Node = _level.world.get_node_or_null("Geometry") if _level.world != null else null
	var ground := world != null and world.is_ancestor_of(n)
	var p := {"node": n, "ground": ground, "box": n.global_transform * n.get_aabb() if ground else AABB(),
			"bare": false, "range": n.visibility_range_end, "shadow": n.cast_shadow}
	_known[n.get_instance_id()] = p
	_pieces.append(p)
	return p


func _on_profile(profile: String) -> void:
	on = profile == "low"
	set_process(on)
	for p in _pieces:
		if is_instance_valid(p.node):
			_limit(p, on)
			if not on and p.bare:
				_strip(p, false)


## How far a piece `size` metres big is drawn, in a place whose fog ends at `fog_end` (0 = none).
static func reach(size: float, fog_end: float) -> float:
	var far := maxf(size / SPECK, SPECK_NEAR)
	return minf(far, fog_end + size * 0.5) if fog_end > 0.0 else far


## Toon things fade into the fog; beams, glass and sky have shaders of their own that may not.
static func _fogged(n: GeometryInstance3D) -> bool:
	var m: Material = n.material_override
	if m == null and n is MeshInstance3D and n.mesh != null and n.mesh.get_surface_count() > 0:
		m = n.get_active_material(0)
	return m is ShaderMaterial and (m as ShaderMaterial).shader == Toon.TOON_SHADER


func _limit(p: Dictionary, low: bool) -> void:
	var n: GeometryInstance3D = p.node
	if p.ground or n is MultiMeshInstance3D:
		return  # the builder has its own limits for these
	if not low:
		n.visibility_range_end = p.range
		n.cast_shadow = p.shadow
		return
	# Things that start folded up or shrunk will grow: count them as at least half their size.
	var s := n.get_aabb().size * n.global_transform.basis.get_scale().abs().max(Vector3.ONE * 0.5)
	var size := s[s.max_axis_index()]
	if size <= 0.0:
		return
	var far := reach(size, _fog_end if _fogged(n) else 0.0)
	n.visibility_range_end = minf(far, p.range) if float(p.range) > 0.0 else far
	if size < SHADOW_SIZE:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _pieces.is_empty():
		return
	var eye := cam.global_position
	for i in mini(BATCH, _pieces.size()):
		_next = (_next + 1) % _pieces.size()
		var p := _pieces[_next]
		if not is_instance_valid(p.node):
			_drop(_next)
			if _pieces.is_empty():
				return
			continue
		var n: GeometryInstance3D = p.node
		var d := 0.0
		if p.ground:
			var box: AABB = p.box
			d = eye.distance_to(eye.clamp(box.position, box.end))
		else:
			d = eye.distance_to(n.global_position)
		if d > OUTLINE_FAR or (p.bare and d > OUTLINE_BACK):
			_strip(p, true)  # again each round: the piece may have changed its material since
		elif p.bare:
			_strip(p, false)


func _drop(at: int) -> void:
	_pieces[at] = _pieces[-1]
	_pieces.pop_back()
	_next = 0
	if _pieces.size() * 2 < _known.size():
		_known.clear()
		for p in _pieces:
			if is_instance_valid(p.node):
				_known[p.node.get_instance_id()] = p


## Leaves the outline out (or puts it back) in the renderer's copy of the piece's materials.
func _strip(p: Dictionary, bare: bool) -> void:
	var n: GeometryInstance3D = p.node
	var rid := n.get_instance()
	if n.material_override != null:
		var twin := Toon.plain(n.material_override) if bare else null
		RenderingServer.instance_geometry_set_material_override(rid, (twin if twin != null else n.material_override).get_rid())
	elif n is MeshInstance3D and n.mesh != null:
		for i in n.get_surface_override_material_count():
			var own: Material = n.get_surface_override_material(i)
			var shown: Material = own if own != null else n.mesh.surface_get_material(i)
			var twin := Toon.plain(shown) if bare else null
			var use: Material = twin if twin != null else own
			RenderingServer.instance_set_surface_override_material(rid, i, use.get_rid() if use != null else RID())
	p.bare = bare
