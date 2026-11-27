class_name LevelBuilder
extends RefCounted
## LevelLayout -> Node3D of placeholder pieces. Everything is created in code (no scene files).
## Enemies are not spawned here; Level does that so the builder stays scene-free.

const LAYER_WORLD: int = 1 << 0
const LAYER_INTERACT: int = 1 << 5
const LAYER_CAMERA_BLOCK: int = 1 << 6
const MASK_HERO: int = 1 << 1
const BODY_LAYERS: int = LAYER_WORLD | LAYER_CAMERA_BLOCK
const RAMP_YAW: Dictionary = {"": 0.0, "n": 0.0, "w": PI / 2.0, "s": PI, "e": -PI / 2.0}

## Collision bodies, one per piece type.
const BODY_NAMES: Dictionary = {
	"floor": "FloorBody", "wall": "WallBody", "ramp": "RampBody",
	"ladder": "LadderBody", "crawl": "CrawlBody",
}


static func build(l: LevelLayout) -> Node3D:
	var root := Node3D.new()
	root.name = l.id if not l.id.is_empty() else "Level"
	var geometry := Node3D.new()
	geometry.name = "Geometry"
	root.add_child(geometry)
	_build_geometry(l, geometry)
	var markers := Node3D.new()
	markers.name = "Markers"
	root.add_child(markers)
	var objects := Node3D.new()
	objects.name = "Objects"
	root.add_child(objects)
	_build_markers(l, markers, objects)
	var nav := NavigationRegion3D.new()
	nav.name = "Nav"
	nav.navigation_mesh = new_nav_mesh()
	root.add_child(nav)
	return root


## Navmesh settings for melee chasers, parsed from the static world colliders (layer 1).
static func new_nav_mesh() -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.4
	nm.agent_height = 1.2
	# Must match the map's cell size (project.godot navigation/3d/default_cell_size) and
	# divide the agent sizes exactly, or Godot ceils them and reports edge errors.
	nm.cell_size = 0.2
	nm.cell_height = 0.2
	nm.agent_max_climb = 0.4
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = LAYER_WORLD
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	return nm


## Bakes the "Nav" region of a built level from its Geometry bodies, synchronously (the web
## export is single-threaded). The parser reads global transforms, so `root` must already be in
## the tree; Level calls this right after adding it. Puzzle objects (gates, blocks) are not part
## of the bake: agents treat them as obstacles they slide along.
static func bake_nav(root: Node3D) -> void:
	if root == null or not root.is_inside_tree():
		return
	var nav := root.get_node_or_null("Nav") as NavigationRegion3D
	var geometry := root.get_node_or_null("Geometry")
	if nav == null or geometry == null:
		return
	var nm := nav.navigation_mesh if nav.navigation_mesh != null else new_nav_mesh()
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, geometry)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav.navigation_mesh = nm


## Height of the walkable surface in a cell. A ladder's `h` is levels climbed, so its floor is
## its `base`.
static func floor_height(c: Dictionary) -> int:
	if str(c.get("piece", "")) == "ladder":
		return int(c.get("base", 0))
	return int(c.get("h", 0))


static func _build_geometry(l: LevelLayout, geometry: Node3D) -> void:
	var size: float = l.cell
	# (name) -> {piece, transforms}: MultiMesh groups keyed by piece + height.
	var groups: Dictionary = {}
	var bodies: Dictionary = {}
	for piece in BODY_NAMES:
		var body := StaticBody3D.new()
		body.name = BODY_NAMES[piece]
		body.collision_layer = BODY_LAYERS
		body.collision_mask = 0
		if piece == "wall" or piece == "crawl":
			body.add_to_group("no_ledge")
		bodies[piece] = body
	for row in l.depth:
		for col in l.width:
			var c: Dictionary = l.cell_at(col, row)
			if c.is_empty():
				continue
			var piece: String = str(c.piece)
			var fh: int = floor_height(c)
			var centre := Vector3((float(col) + 0.5) * size, 0.0, (float(row) + 0.5) * size)
			var body: StaticBody3D = bodies[piece]
			match piece:
				"wall":
					_group_add(groups, "wall", "wall_h0", Transform3D(Basis.IDENTITY, centre))
					_shape(body, Kit.shape("wall", size), centre + Vector3(0, 1.5, 0))
				"floor":
					_add_floor_like(groups, "floor", fh, centre, size)
					_shape(body, _floor_box(fh, size), centre + Vector3(0, (fh - 0.4) / 2.0, 0))
				"crawl":
					_add_floor_like(groups, "crawl", fh, centre, size)
					_shape(body, _floor_box(fh, size), centre + Vector3(0, (fh - 0.4) / 2.0, 0))
					_shape(
						body, Kit.shape("crawl_ceiling", size),
						centre + Vector3(0, fh + Kit.CRAWL_CEILING + Kit.CRAWL_SLAB / 2.0, 0)
					)
					_add_crawl_zone(geometry, centre, fh, size)
				"ramp":
					var yaw: float = float(RAMP_YAW.get(str(c.dir), 0.0))
					var basis := Basis(Vector3.UP, yaw)
					var at := centre + Vector3(0, fh, 0)
					_group_add(groups, "ramp", "ramp_h%d" % fh, Transform3D(basis, at))
					_add_pillar(groups, fh, centre, size)
					if fh > 0:
						_shape(body, _floor_box(fh, size), centre + Vector3(0, (fh - 0.4) / 2.0, 0))
					_shape(body, Kit.shape("ramp", size), Transform3D(basis, at))
				"ladder":
					var levels: int = maxi(int(c.h), 0)
					_add_floor_like(groups, "floor", fh, centre, size)
					_shape(body, _floor_box(fh, size), centre + Vector3(0, (fh - 0.4) / 2.0, 0))
					for i in levels:
						var seg := centre + Vector3(0, fh + i, 0)
						_group_add(groups, "ladder", "ladder_h%d" % levels, Transform3D(Basis.IDENTITY, seg))
					_add_ladder_area(geometry, centre, fh, levels, str(c.dir), size)
	for name in groups:
		geometry.add_child(_multimesh_instance(str(name), groups[name], size))
	for piece in BODY_NAMES:
		var body: StaticBody3D = bodies[piece]
		if body.get_child_count() > 0 or piece == "floor":
			geometry.add_child(body)
		else:
			body.free()


## Floor slab at its height plus a pillar down to 0 when raised.
static func _add_floor_like(
	groups: Dictionary, piece: String, fh: int, centre: Vector3, size: float
) -> void:
	_group_add(groups, piece, "%s_h%d" % [piece, fh], Transform3D(Basis.IDENTITY, centre + Vector3(0, fh, 0)))
	_add_pillar(groups, fh, centre, size)


static func _add_pillar(groups: Dictionary, fh: int, centre: Vector3, _size: float) -> void:
	if fh <= 0:
		return
	var basis := Basis.IDENTITY.scaled(Vector3(1.0, float(fh) - 0.02, 1.0))
	_group_add(groups, "pillar", "pillar_h%d" % fh, Transform3D(basis, centre))


static func _group_add(groups: Dictionary, piece: String, key: String, t: Transform3D) -> void:
	if not groups.has(key):
		groups[key] = {"piece": piece, "transforms": []}
	(groups[key].transforms as Array).append(t)


static func _multimesh_instance(key: String, group: Dictionary, size: float) -> MultiMeshInstance3D:
	var piece: String = group.piece
	var transforms: Array = group.transforms
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.mesh(piece, size)
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = key
	inst.multimesh = mm
	var colour_piece: String = "floor" if piece == "pillar" else piece
	inst.material_override = Toon.material(Kit.color(colour_piece))
	return inst


static var _floor_boxes: Dictionary = {}


## Box spanning y -0.4 .. fh, centred on the cell; the caller offsets it by (fh - 0.4) / 2.
static func _floor_box(fh: int, size: float) -> BoxShape3D:
	var key := "%d|%s" % [fh, size]
	if not _floor_boxes.has(key):
		var b := BoxShape3D.new()
		b.size = Vector3(size, float(fh) + Kit.FLOOR_THICKNESS, size)
		_floor_boxes[key] = b
	return _floor_boxes[key]


static func _shape(body: StaticBody3D, shape: Shape3D, at: Variant) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	if at is Transform3D:
		cs.transform = at
	else:
		cs.position = at
	body.add_child(cs)


static func _add_ladder_area(
	geometry: Node3D, centre: Vector3, fh: int, levels: int, dir: String, size: float
) -> void:
	geometry.add_child(make_ladder_area(centre, fh, levels, dir, size), true)


## Climb volume for a ladder (or a grown vine) on the cell centred at `centre` (x/z), from
## floor `fh` up `levels`. Positioned at (centre.x, fh, centre.z).
static func make_ladder_area(centre: Vector3, fh: int, levels: int, dir: String, size: float) -> Ladder:
	var area := Ladder.new()
	area.name = "Ladder"
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = MASK_HERO
	area.position = Vector3(centre.x, float(fh), centre.z)
	area.setup(float(fh) * 1.0, float(fh + levels) * 1.0)
	area.set_meta("dir", dir)
	# Thin box on the entry face (the side opposite `dir`), taller than the climb by 0.5 m.
	var d: Vector3 = Ladder.dir_vector(dir)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var depth := 0.8
	var lateral := size * 0.8
	var h := float(levels) + 0.5
	box.size = Vector3(lateral if absf(d.x) < 0.5 else depth, h, lateral if absf(d.z) < 0.5 else depth)
	cs.shape = box
	cs.position = Vector3(0, h / 2.0, 0) - d * (size * 0.5 - depth * 0.5)
	area.add_child(cs)
	return area


static func _add_crawl_zone(geometry: Node3D, centre: Vector3, fh: int, size: float) -> void:
	var area := CrawlZone.new()
	area.name = "CrawlZone"
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = MASK_HERO
	area.position = centre + Vector3(0, float(fh), 0)
	area.setup()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Wider than the cell on its open sides so the hero is already crouched when entering.
	box.size = Vector3(size + 1.0, Kit.CRAWL_CEILING, size + 1.0)
	cs.shape = box
	cs.position = Vector3(0, Kit.CRAWL_CEILING / 2.0, 0)
	area.add_child(cs)
	geometry.add_child(area, true)


static func _marker_cell(m: Dictionary) -> Vector2i:
	var at: Array = m.get("at", [0, 0])
	return Vector2i(int(floorf(float(at[0]))), int(floorf(float(at[1]))))


static func _build_markers(l: LevelLayout, markers: Node3D, objects: Node3D) -> void:
	var all: Array = []
	for t in LevelLayout.MARKER_TYPES:
		all.append_array(l.markers_of(t))
	for item in all:
		var m: Dictionary = item
		var mid: String = str(m.id)
		var cell: Vector2i = _marker_cell(m)
		var fh: int = floor_height(l.cell_at(cell.x, cell.y))
		var pos: Vector3 = l.world_pos(cell.x, cell.y, float(fh))
		var node := Marker3D.new()
		node.name = mid
		node.position = pos
		node.set_meta("marker", m)
		markers.add_child(node)
		var obj: Node3D = _make_object(l, m, pos, fh)
		if obj != null:
			obj.name = mid
			obj.position = pos
			objects.add_child(obj)


static func _make_object(l: LevelLayout, m: Dictionary, pos: Vector3, fh: int = 0) -> Node3D:
	var size: float = l.cell
	match str(m.type):
		"switch":
			var sw := Switch.new()
			sw.setup(m)
			return sw
		"plate":
			var plate := Plate.new()
			plate.setup(m, size)
			return plate
		"gate":
			var gate := Gate.new()
			gate.setup(m, size)
			return gate
		"barrier":
			var bar := Barrier.new()
			bar.setup(m, size)
			return bar
		"brazier":
			var br := Brazier.new()
			br.setup(m)
			return br
		"torch":
			var torch := Torch.new()
			torch.setup(m)
			return torch
		"hidden":
			var hp := HiddenPlatform.new()
			hp.setup(l, m, pos)
			return hp
		"trail":
			var trail := Trail.new()
			trail.setup(l, m, pos)
			return trail
		"extra":
			var ex2 := ExtraPickup.new()
			ex2.setup(m)
			return ex2
		"seed_spot":
			var spot := SeedSpot.new()
			spot.setup(m, size, fh)
			return spot
		"nest":
			var nest := SpiritNest.new()
			nest.setup(m)
			return nest
		"chest":
			var chest := Chest.new()
			chest.setup(m)
			return chest
		"heart", "folklore":
			var pk := Pickup.new()
			pk.setup_marker(m)
			return pk
		"block":
			var block := PushableBlock.new()
			block.weight = str(m.get("weight", "light"))
			block.set_meta("weight", block.weight)
			block.collision_layer = LAYER_WORLD
			block.collision_mask = 0
			var edge := size * 0.9
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(edge, edge, edge)
			cs.shape = box
			cs.position = Vector3(0, edge / 2.0, 0)
			block.add_child(cs)
			var colour := Color("#7a5a3a") if block.weight == "light" else Color("#5a4a5e")
			block.add_child(_box_mesh(Vector3(edge, edge, edge), Vector3(0, edge / 2.0, 0), colour))
			return block
		"checkpoint":
			var cp := Checkpoint.new()
			cp.marker_id = str(m.id)
			_area_shell(cp, size, Color("#e0a526"))
			return cp
		"exit":
			var ex := LevelExit.new()
			ex.marker_id = str(m.id)
			_area_shell(ex, size, Color("#6b3fa0"))
			return ex
		"camera_volume":
			var vol := Area3D.new()
			vol.add_to_group("camera_volume")
			vol.set_meta("distance", float(m.get("distance", 6.0)))
			vol.collision_layer = LAYER_INTERACT
			vol.collision_mask = MASK_HERO
			var cs2 := CollisionShape3D.new()
			var box2 := BoxShape3D.new()
			box2.size = Vector3(size, 3.0, size)
			cs2.shape = box2
			cs2.position = Vector3(0, 1.5, 0)
			vol.add_child(cs2)
			return vol
	return null


## Area3D shell on the interact layer, with a small visible marker mesh.
static func _area_shell(area: Area3D, size: float, colour: Color) -> void:
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = MASK_HERO
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size * 0.8, 2.0, size * 0.8)
	cs.shape = box
	cs.position = Vector3(0, 1.0, 0)
	area.add_child(cs)
	area.add_child(_box_mesh(Vector3(0.3, 1.2, 0.3), Vector3(0, 0.6, 0), colour))


## Hurtbox (team "enemy", so hero hitboxes and shots reach it) with a box shape, for puzzle
## objects. `owner_node` receives take_hit(info).
static func make_hurtbox(owner_node: Node, box_size: Vector3, at: Vector3) -> Hurtbox:
	var hb := Hurtbox.new()
	hb.name = "Hurtbox"
	hb.set_team("enemy")
	hb.owner_node = owner_node
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	cs.shape = box
	cs.position = at
	hb.add_child(cs)
	return hb


static func box_mesh(size: Vector3, at: Vector3, colour: Color) -> MeshInstance3D:
	return _box_mesh(size, at, colour)


static func _box_mesh(size: Vector3, at: Vector3, colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	mi.material_override = Toon.material(colour)
	return mi
