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
	"ladder": "LadderBody", "crawl": "CrawlBody", "bridge": "BridgeBody",
}
## Forest floor: each top corner moves up or down by up to this much (seeded, visual only).
const FLOOR_JITTER: float = 0.06
## A hut's collision box: the walls and the roof (it blocks the hero and the camera).
const HUT_HEIGHT: float = 3.4
const LANTERN_FLAME := Color("#ffb347")
const LANTERN_UNLIT := Color("#3a3a3a")
const SPIRIT_LIGHT := Color("#9fe8ff")
## Multimeshes of plants are split into squares of this many cells, so what is behind the camera
## or far away is not drawn.
const CHUNK := 14
const SHRINE_WALL := "dungeon/wall.gltf.glb"
const SHRINE_FLOOR := "dungeon/floor_tile_large.gltf.glb"
const HUT_WALL := Color("#7a5a3a")
const HUT_ROOF := Color("#8a7a4a")
const HUT_OVERHANG := 0.34
const SHRINE_LIT := Color("#ffcf6a")

## The MultiMesh group keys of the last build_geometry (tests read them; headless runs drop
## MultiMesh transforms, so the builder's own groups are what is checked).
static var last_groups: Dictionary = {}


static func build(l: LevelLayout) -> Node3D:
	var root := Node3D.new()
	root.name = l.id if not l.id.is_empty() else "Level"
	var geometry := Node3D.new()
	geometry.name = "Geometry"
	root.add_child(geometry)
	var hf := forest_height_field(l)
	_build_geometry(l, geometry, hf)
	var markers := Node3D.new()
	markers.name = "Markers"
	root.add_child(markers)
	var objects := Node3D.new()
	objects.name = "Objects"
	root.add_child(objects)
	var decor := Node3D.new()
	decor.name = "Decor"
	root.add_child(decor)
	_build_markers(l, markers, objects, decor, hf)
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


static func _build_geometry(l: LevelLayout, geometry: Node3D, hf: HeightField = null) -> void:
	var size: float = l.cell
	var themed := l.theme != "dev"
	var look: GroundLook = GroundLook.make(l, Moods.of(l)) if themed else null
	# (name) -> {piece, transforms}: MultiMesh groups keyed by piece + height.
	var groups: Dictionary = {}
	var bodies: Dictionary = {}
	# Themed floors are merged into one mesh per colour ("grass", "path") so each cell's top can
	# be jittered; collision stays the flat per-cell boxes.
	var floor_tools: Dictionary = {}
	var water: WaterZone = null
	var huts := hut_cells(l)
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
			var body: StaticBody3D = bodies.get(piece) as StaticBody3D
			match piece:
				"wall":
					if huts.has(Vector2i(col, row)):
						# A hut stands here (a wall cell): ground under it, no trees through its roof.
						var ground := {"piece": "floor", "h": 0, "dir": ""}
						if themed:
							_add_themed_floor(l, floor_tools, groups, col, row, ground, 0, centre, size)
						else:
							_add_floor_like(groups, "floor", 0, centre, size)
					elif themed:
						_add_themed_wall(l, groups, col, row, centre, size, hf)
					else:
						_group_add(groups, "wall", "wall_h0", Transform3D(Basis.IDENTITY, centre))
					# Taller than Kit.WALL_HEIGHT next to raised floors, so no jump from them clears it.
					var wh := wall_collision_height(l, col, row)
					_shape(body, _wall_box(wh, size), centre + Vector3(0, wh / 2.0, 0))
				"floor":
					if themed:
						_add_themed_floor(l, floor_tools, groups, col, row, c, fh, centre, size)
					else:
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
					if themed:
						_add_themed_floor(l, floor_tools, groups, col, row, c, fh, centre, size)
					else:
						_add_floor_like(groups, "floor", fh, centre, size)
					_shape(body, _floor_box(fh, size), centre + Vector3(0, (fh - 0.4) / 2.0, 0))
					# The rungs face `dir` (the mesh is built against the north face, like a ramp).
					var lb := ladder_basis(str(c.dir))
					for i in levels:
						var seg := centre + Vector3(0, fh + i, 0)
						_group_add(groups, "ladder", "ladder_h%d" % levels, Transform3D(lb, seg))
					_add_ladder_area(geometry, centre, fh, levels, str(c.dir), size)
				"bridge":
					# Planks run along `dir` (n/s by default, e/w turns them); a thin slab collides.
					var turn := PI / 2.0 if str(c.dir) == "e" or str(c.dir) == "w" else 0.0
					_group_add(groups, "bridge", "bridge_h%d" % fh,
							Transform3D(Basis(Vector3.UP, turn), centre + Vector3(0, fh, 0)))
					_shape(body, Kit.shape("bridge", size), centre + Vector3(0, fh - Kit.BRIDGE_THICKNESS * 0.5, 0))
				"water":
					_group_add(groups, "water", "water_h%d" % fh,
							Transform3D(Basis.IDENTITY, centre + Vector3(0, fh - Kit.WATER_DROP, 0)))
					if water == null:
						water = WaterZone.new()
						geometry.add_child(water)
					water.add_cell(centre, fh, size)
	if themed:
		_add_wilds(l, groups, hf)
	last_groups = {}
	var fogged := float(Moods.of(l).get("fog_end", 0.0)) if themed else 0.0
	for name in groups:
		if groups[name].has("chunk") and float(groups[name].get("reach", 0.0)) <= 0.0:
			groups[name]["reach"] = fogged  # past here a plant is nothing but fog colour
		last_groups[name] = (groups[name].transforms as Array).size()
		for inst in _instances(str(name), groups[name], size, look):
			geometry.add_child(inst)
	for key in floor_tools:
		var mi := MeshInstance3D.new()
		mi.name = "ForestFloor_%s" % str(key)
		mi.mesh = (floor_tools[key] as SurfaceTool).commit()
		mi.material_override = look.ground
		# The pillars and cliff panels below cast the terraces' shadows; the floor's own cell
		# sides would only draw seams across it.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.add_child(mi)
	if hf != null:
		var terrain := MeshInstance3D.new()
		terrain.name = "Terrain"
		terrain.mesh = terrain_mesh(l, hf)
		terrain.material_override = look.hills
		# Visual hills only block the follow camera (never the hero, enemies or the navmesh bake,
		# which reads layer 1 only), so the spring arm doesn't end up inside them.
		var cam_body := StaticBody3D.new()
		cam_body.name = "TerrainCameraBody"
		cam_body.collision_layer = LAYER_CAMERA_BLOCK
		cam_body.collision_mask = 0
		var cam_cs := CollisionShape3D.new()
		cam_cs.shape = terrain.mesh.create_trimesh_shape()
		cam_body.add_child(cam_cs)
		terrain.add_child(cam_body)
		geometry.add_child(terrain)
	if themed:
		_add_abyss(l, geometry, look)
	for piece in BODY_NAMES:
		var body: StaticBody3D = bodies[piece]
		if body.get_child_count() > 0 or piece == "floor":
			geometry.add_child(body)
		else:
			body.free()


## The layout's heightmap for a forest or burrow level (visual hills), or null: no heightmap, a missing
## file, or any other theme.
static func forest_height_field(l: LevelLayout) -> HeightField:
	if l.base_theme() != "forest" and l.base_theme() != "burrow":
		return null
	return HeightField.load_for(l)


## How far the terrain lifts wall cell (col, row): the average of its 4 corners, the middle of
## its quad, so trees and rocks sit on the ground instead of floating.
static func wall_lift(l: LevelLayout, hf: HeightField, col: int, row: int) -> float:
	if hf == null:
		return 0.0
	return (hf.corner_height(l, col, row) + hf.corner_height(l, col + 1, row)
			+ hf.corner_height(l, col, row + 1) + hf.corner_height(l, col + 1, row + 1)) * 0.25


## The forest hills: one quad per wall cell that is not under a hut (6 vertices each), its
## corners at HeightField.corner_height. Flat-shaded; coloured by the caller's material.
static func terrain_mesh(l: LevelLayout, hf: HeightField) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var huts := hut_cells(l)
	var size := l.cell
	for row in l.depth:
		for col in l.width:
			if str(l.cell_at(col, row).get("piece", "")) != "wall" or huts.has(Vector2i(col, row)):
				continue
			var x0 := float(col) * size
			var x1 := float(col + 1) * size
			var z0 := float(row) * size
			var z1 := float(row + 1) * size
			var a := Vector3(x0, hf.corner_height(l, col, row), z0)
			var b := Vector3(x1, hf.corner_height(l, col + 1, row), z0)
			var c := Vector3(x1, hf.corner_height(l, col + 1, row + 1), z1)
			var d := Vector3(x0, hf.corner_height(l, col, row + 1), z1)
			# Clockwise seen from above, so the top faces up.
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Every cell a hut or other solid landmark covers ({Vector2i: true}): `size` cells square from `at`.
## The validator requires them to be wall cells; the builder draws ground there instead of trees.
static func hut_cells(l: LevelLayout) -> Dictionary:
	var out: Dictionary = {}
	var solid: Array = []
	for type in LevelLayout.solid_decor():
		solid.append_array(l.markers_of(type))
	for m in solid:
		var at := _marker_cell(m)
		var sz := clampi(int((m as Dictionary).get("size", 1)), 1, 3)
		for dr in sz:
			for dc in sz:
				out[at + Vector2i(dc, dr)] = true
	return out


## A seeded generator for one cell's scatter (same level seed and cell -> same numbers).
static func scatter_rng(l: LevelLayout, col: int, row: int, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector4i(col, row, salt, l.scatter_seed))
	return r


## The forest floor's offset at grid corner (ix, iz) of height `h`: shared corners match.
static func corner_jitter(l: LevelLayout, ix: int, iz: int, h: int) -> float:
	var r := scatter_rng(l, ix, iz, 1000 + h)
	return r.randf_range(-FLOOR_JITTER, FLOOR_JITTER)


static func _add_themed_floor(l: LevelLayout, tools: Dictionary, groups: Dictionary, col: int, row: int,
		c: Dictionary, fh: int, centre: Vector3, size: float) -> void:
	var key := "path" if bool(c.get("path", false)) else "grass"
	if not tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = st
	var half := size * 0.5
	var dy := PackedFloat32Array([
		corner_jitter(l, col, row, fh), corner_jitter(l, col + 1, row, fh),
		corner_jitter(l, col + 1, row + 1, fh), corner_jitter(l, col, row + 1, fh),
	])
	Kit.add_jittered_box(tools[key] as SurfaceTool,
			centre + Vector3(-half, float(fh) - Kit.FLOOR_THICKNESS, -half),
			centre + Vector3(half, float(fh), half), dy)
	_add_pillar(groups, fh, centre, size)
	if l.base_theme() == "shrine":
		# Dungeon floor tiles over the shrine's ground, just above its jitter.
		var tile := Kit.model_mesh(SHRINE_FLOOR)
		if tile != null:
			var k := size / maxf(tile.get_aabb().size.x, 0.01)
			_group_add_mesh(groups, "shrine_floor", tile,
					Transform3D(Basis.IDENTITY.scaled(Vector3(k, k, k)), centre + Vector3(0, float(fh) + FLOOR_JITTER + 0.01, 0)))
			# Drawn by square, and flat tiles have no shadow to cast.
			groups["shrine_floor"]["chunk"] = float(CHUNK) * l.cell
			groups["shrine_floor"]["shadow"] = false


## A forest wall cell: 2-3 cone trees (seeded), or a rock face where it borders floors of
## different heights, so ledges still read. The shrine theme draws stone blocks.
static func _add_themed_wall(l: LevelLayout, groups: Dictionary, col: int, row: int,
		centre: Vector3, size: float, hf: HeightField = null) -> void:
	if l.base_theme() == "shrine":
		_group_add(groups, "stone_wall", "stone_wall", Transform3D(Basis.IDENTITY, centre))
		_add_shrine_wall_faces(l, groups, col, row, centre, size)
		return
	if l.base_theme() == "burrow" and hf == null:
		# The workshop: packed earth behind timber.
		_group_add(groups, "earth_wall", "earth_wall", Transform3D(Basis.IDENTITY, centre))
		for d in LayoutValidator.NEIGHBOURS:
			if l.is_walkable(col + d.x, row + d.y):
				var out := Vector3(float(d.x), 0.0, float(d.y))
				_group_add_mesh(groups, "timber", BurrowLook.timber(),
						Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), centre + out * size * 0.5))
				groups["timber"]["chunk"] = float(CHUNK) * l.cell
				groups["timber"]["shadow"] = false
		return
	if is_rock_wall(l, col, row):
		var rng := scatter_rng(l, col, row, 20)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var tall := rng.randf_range(0.85, 1.25) * l.wall_top(col, row) / Kit.WALL_HEIGHT
		_group_add(groups, "rock_face", "rock_face",
				Transform3D(turn * Basis.from_scale(Vector3(1.0, tall, 1.0)), centre))
		return
	# Full trees only where the player sees them up close, within NEAR_TREES cells of walkable
	# ground. Deeper forest keeps cheap round crowns, dark shapes in the haze.
	if l.base_theme() == "burrow":
		# Deeper in, one big shape every few cells is enough to fill the dark.
		if near_walkable(l, col, row, NEAR_TREES) or (col * 7 + row * 5) % 11 == 0:
			for p in BurrowLook.wall_plants(l, col, row, hf):
				_add_plant(l, groups, str(p[0]), p[1], 0.0 if is_big_plant(str(p[0])) else GroundCover.NEAR_RANGE)
		return
	if near_walkable(l, col, row, NEAR_TREES):
		if Moods.of(l).has("trees"):
			for p in BurrowLook.wall_plants(l, col, row, hf):
				_add_plant(l, groups, str(p[0]), p[1], 0.0 if is_big_plant(str(p[0])) or Flora.TREES.has(str(p[0])) else GroundCover.NEAR_RANGE)
			return
		for p in flora_transforms(l, col, row, hf):
			_add_plant(l, groups, str(p[0]), p[1], 0.0)
		return
	var far := str(Moods.of(l).get("far", ""))
	if far != "":
		var rng := scatter_rng(l, col, row, 22)
		if far != "none" and rng.randf() < 0.75:
			_add_plant(l, groups, far, _stand(rng, centre + Vector3(rng.randf_range(-0.5, 0.5), wall_lift(l, hf, col, row) - centre.y - 0.08,
					rng.randf_range(-0.5, 0.5)), rng.randf_range(0.8, 1.35)), 0.0)
			groups["flora_" + far]["shadow"] = false
		return
	for t in tree_transforms(l, col, row, hf):
		_group_add(groups, "tree_trunk", "tree_trunk", (t as Array)[0])
		_group_add(groups, "tree_canopy", "tree_canopy", (t as Array)[1])
	for key in ["tree_trunk", "tree_canopy"]:
		# Behind the full trees: drawn by square, and their shadows never reach the clearing.
		groups[key]["chunk"] = float(CHUNK) * l.cell
		groups[key]["shadow"] = false


## One plant into its chunked group. `reach` > 0 stops drawing it beyond that many metres.
static func _add_plant(l: LevelLayout, groups: Dictionary, kind: String, t: Transform3D, reach: float) -> void:
	var mesh := Flora.mesh(kind, Moods.color(Moods.of(l), "tint"))
	if mesh == null:
		return
	var key := "flora_" + kind
	_group_add_mesh(groups, key, mesh, t)
	groups[key]["chunk"] = float(CHUNK) * l.cell
	groups[key]["reach"] = reach
	# Tufts and litter cast no shadow: too many, too small.
	groups[key]["shadow"] = reach <= 0.0 and (Flora.TREES.has(kind) or is_big_plant(kind))


## [[Flora kind, Transform3D], ...] for wall cell (col, row): one tall tree and the undergrowth
## that closes the gap between it and the clearing. Neighbouring cells share a character (bamboo
## grove, banana patch, old forest), so places look different from each other.
static func flora_transforms(l: LevelLayout, col: int, row: int, hf: HeightField = null) -> Array:
	var out: Array = []
	var rng := scatter_rng(l, col, row, 50)
	var ground := Vector3((float(col) + 0.5) * l.cell, wall_lift(l, hf, col, row), (float(row) + 0.5) * l.cell)
	var kind := _tree_kind(l, col, row, rng)
	var sc := rng.randf_range(0.82, 1.2)
	var at := ground + Vector3(rng.randf_range(-0.35, 0.35), -0.08, rng.randf_range(-0.35, 0.35))
	out.append([kind, _stand(rng, at, sc)])
	if kind != "bamboo" and rng.randf() < 0.35:
		out.append(["tibig", _stand(rng, ground + Vector3(rng.randf_range(-0.7, 0.7), -0.08, rng.randf_range(-0.7, 0.7)),
				rng.randf_range(0.7, 1.0))])
	for i in 2 + rng.randi_range(0, 1):
		var a := TAU * (float(i) + rng.randf() * 0.7) / 3.0
		var spot := ground + Vector3(cos(a), 0.0, sin(a)) * l.cell * rng.randf_range(0.34, 0.48)
		out.append([Flora.UNDERGROWTH[rng.randi() % Flora.UNDERGROWTH.size()], _stand(rng, spot, rng.randf_range(0.8, 1.35))])
	return out


static func _stand(rng: RandomNumberGenerator, at: Vector3, sc: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), at)


static func _tree_kind(l: LevelLayout, col: int, row: int, rng: RandomNumberGenerator) -> String:
	if rng.randf() < float(Moods.of(l).get("dead", 0.05)):
		return "bare"
	# One character per 6-cell patch, frayed at its borders.
	var pc := floori((float(col) + rng.randf_range(-1.5, 1.5)) / 6.0)
	var pr := floori((float(row) + rng.randf_range(-1.5, 1.5)) / 6.0)
	var patch := scatter_rng(l, pc, pr, 60).randf()
	if patch < 0.2:
		return "bamboo"
	if patch < 0.38:
		return "banana" if rng.randf() < 0.65 else "coconut"
	if patch < 0.5:
		return "coconut" if rng.randf() < 0.5 else "tibig"
	return "broadleaf_a" if rng.randf() < 0.55 else "broadleaf_b"


## What grows and juts out over a themed level: cliff panels on every drop, ground cover, vines,
## trees on the far hills.
static func _add_wilds(l: LevelLayout, groups: Dictionary, hf: HeightField) -> void:
	var dense := true
	var loop := Engine.get_main_loop() as SceneTree
	var display := loop.root.get_node_or_null("Display") if loop != null else null
	if display != null:
		dense = str(display.call("profile")) != "low"
	var add := func(kind: String, t: Transform3D, reach: float) -> void:
		_add_plant(l, groups, kind, t, reach)
	for f in Crags.faces(l, hf):
		_group_add_mesh(groups, "crag", Crags.panel(l.cell), f)
		var rng := scatter_rng(l, int(f.origin.x * 2.0), int(f.origin.z * 2.0), 70)
		if l.base_theme() == "forest" and rng.randf() < 0.3:
			add.call("vines", Transform3D(f.basis.orthonormalized(), f.origin + f.basis.orthonormalized().z * 0.2), GroundCover.NEAR_RANGE)
	if l.base_theme() == "burrow":
		BurrowLook.scatter(l, dense, add)
		return
	if l.base_theme() != "forest":
		_add_overgrowth(l, add)
		return
	if Moods.of(l).has("floor"):
		BurrowLook.scatter(l, dense, add)
	else:
		GroundCover.scatter(l, dense, add)
	var far := str(Moods.of(l).get("far", ""))
	if far == "none":
		return
	for ring in [1, 2, 3]:
		for k in range(0, Crags.RING_STEPS, 1 if dense else 2):
			var rng := scatter_rng(l, k, ring, 910)
			var at := Crags.hill_point(l, ring, k)
			var sc := rng.randf_range(1.0, 1.7)
			if far != "":
				add.call(far, _stand(rng, at, sc * 1.2), 0.0)
				continue
			_group_add(groups, "tree_canopy", "tree_canopy",
					Transform3D(Basis.from_scale(Vector3.ONE * sc), at + Vector3(0, Kit.TREE_CANOPY_H * 0.35 * sc, 0)))


## The shrine: the forest pushing back in. Vines on the walls, roots, litter and rubble.
static func _add_overgrowth(l: LevelLayout, add: Callable) -> void:
	var bare := GroundCover.bare_cells(l)
	var shafts: Array = [] if l.open_sky else ShrineLook.shaft_cells(l)
	for row in l.depth:
		for col in l.width:
			var c := l.cell_at(col, row)
			if str(c.get("piece", "")) != "floor" or bare.has(Vector2i(col, row)):
				continue
			var rng := scatter_rng(l, col, row, 80)
			var y := float(int(c.get("h", 0)))
			var centre := Vector3((float(col) + 0.5) * l.cell, y, (float(row) + 0.5) * l.cell)
			for d in LayoutValidator.NEIGHBOURS:
				if str(l.cell_at(col + d.x, row + d.y).get("piece", "")) != "wall":
					continue
				var dir := Vector3(float(d.x), 0.0, float(d.y))
				if rng.randf() < 0.24:
					add.call("vines", Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)),
							centre + dir * (l.cell * 0.5 - 0.06) + Vector3.UP * (Kit.WALL_HEIGHT - y * 0.5)), GroundCover.NEAR_RANGE)
				if rng.randf() < 0.22:
					add.call(["roots", "fern", "pebbles", "grass"][rng.randi() % 4],
							_stand(rng, centre + dir * l.cell * 0.4 + Vector3.UP * 0.05, rng.randf_range(0.7, 1.2)), GroundCover.NEAR_RANGE)
			if shafts.has(Vector2i(col, row)):
				# Things grow where the moon gets in.
				for i in 5:
					var a := TAU * (float(i) + rng.randf() * 0.6) / 5.0
					add.call(["grass", "fern", "grass", "leaves"][rng.randi() % 4],
							_stand(rng, centre + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.25, 1.1) + Vector3.UP * 0.06,
							rng.randf_range(0.7, 1.15)), GroundCover.NEAR_RANGE)
			if rng.randf() < 0.12:
				add.call("leaves", _stand(rng, centre + Vector3.UP * 0.05, 1.0), GroundCover.NEAR_RANGE)


## KayKit dungeon wall panels on the faces of a shrine wall cell that border walkable cells,
## just inside the stone block (the block stays for its top and collision is unchanged).
static func _add_shrine_wall_faces(l: LevelLayout, groups: Dictionary, col: int, row: int,
		centre: Vector3, size: float) -> void:
	var wall := Kit.model_mesh(SHRINE_WALL)
	if wall == null:
		return
	var ab := wall.get_aabb()
	var kx := size / maxf(ab.size.x, 0.01)
	var ky := Kit.WALL_HEIGHT / maxf(ab.size.y, 0.01)
	var kz := 0.5 / maxf(ab.size.z, 0.01)
	var half := size * 0.5
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var dv: Vector2i = d
		if not l.is_walkable(col + dv.x, row + dv.y):
			continue
		var out := Vector3(float(dv.x), 0.0, float(dv.y))
		# The panel's thin axis is Z: turn it to face `out`.
		var basis := Basis(Vector3.UP, atan2(out.x, out.z)) * Basis.from_scale(Vector3(kx, ky, kz))
		_group_add_mesh(groups, "shrine_wall", wall, Transform3D(basis, centre + out * (half - 0.24)))
		# The stone block behind each panel casts the wall's shadow.
		groups["shrine_wall"]["chunk"] = float(CHUNK) * l.cell
		groups["shrine_wall"]["shadow"] = false


## True when the walkable cells around wall (col, row) (8 neighbours) stand at two or more
## different floor heights: the wall is a cliff between levels.
## Wall cells farther than this (Chebyshev, in cells) from walkable ground get cheap trees.
const NEAR_TREES := 1


## True when a walkable cell lies within `reach` cells (Chebyshev) of (col, row).
static func near_walkable(l: LevelLayout, col: int, row: int, reach: int) -> bool:
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if l.is_walkable(col + dx, row + dz):
				return true
	return false


## Height (m) of wall cell (col, row)'s collision box: LevelLayout.wall_top (Kit.WALL_HEIGHT plus
## the highest neighbouring walkable surface). Visuals keep Kit.WALL_HEIGHT. Hut cells follow the
## same rule (their neighbours are h0 floors, so they stay at 3 m).
static func wall_collision_height(l: LevelLayout, col: int, row: int) -> float:
	return l.wall_top(col, row)


static func is_rock_wall(l: LevelLayout, col: int, row: int) -> bool:
	if l.base_theme() == "shrine":
		return false
	if is_cliff(l, col, row):
		return true
	var bare_rock := float(Moods.of(l).get("cliffs", 0.0))
	return bare_rock > 0.0 and near_walkable(l, col, row, NEAR_TREES) \
			and scatter_rng(l, col, row, 21).randf() < bare_rock


static func is_cliff(l: LevelLayout, col: int, row: int) -> bool:
	var heights: Dictionary = {}
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dz == 0:
				continue
			if l.is_walkable(col + dx, row + dz):
				heights[floor_height(l.cell_at(col + dx, row + dz))] = true
	return heights.size() >= 2


## [[trunk, canopy], ...] for the 2-3 trees of wall cell (col, row), seeded from the cell.
static func tree_transforms(l: LevelLayout, col: int, row: int, hf: HeightField = null) -> Array:
	var size := l.cell
	var rng := scatter_rng(l, col, row)
	var centre := Vector3((float(col) + 0.5) * size, wall_lift(l, hf, col, row), (float(row) + 0.5) * size)
	var out: Array = []
	for i in 2 + rng.randi_range(0, 1):
		var off := Vector3(rng.randf_range(-0.3, 0.3) * size, 0.0, rng.randf_range(-0.3, 0.3) * size)
		var sc := rng.randf_range(0.8, 1.3)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
		var base := centre + off
		var trunk := Transform3D(basis, base + Vector3(0, Kit.TREE_TRUNK_H * 0.5 * sc, 0))
		var canopy := Transform3D(basis, base + Vector3(0, (Kit.TREE_TRUNK_H * 0.75 + Kit.TREE_CANOPY_H * 0.5) * sc, 0))
		out.append([trunk, canopy])
	return out


## Themed void: a dark plane far below with a thin mist layer above it. The shrine also gets a
## roof seen only from below (single-sided, facing down) so the follow camera looks through it.
static func _add_abyss(l: LevelLayout, geometry: Node3D, look: GroundLook) -> void:
	var w := float(l.width) * l.cell
	var d := float(l.depth) * l.cell
	var centre := Vector3(w * 0.5, 0.0, d * 0.5)
	var abyss := MeshInstance3D.new()
	abyss.name = "Abyss"
	var pm := PlaneMesh.new()
	pm.size = Vector2(w + 160.0, d + 160.0)
	abyss.mesh = pm
	abyss.position = centre + Vector3(0, minf(l.kill_y + 2.0, -4.0), 0)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#05060a")
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	abyss.material_override = dark
	geometry.add_child(abyss)
	var mist := MeshInstance3D.new()
	mist.name = "Mist"
	var mm := PlaneMesh.new()
	mm.size = Vector2(w + 60.0, d + 60.0)
	mist.mesh = mm
	mist.position = centre + Vector3(0, -1.6, 0)
	mist.material_override = look.mist
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(mist)
	if l.base_theme() == "forest" or l.open_sky or (l.base_theme() == "burrow" and l.heightmap != ""):
		var far := MeshInstance3D.new()
		far.name = "FarHills"
		far.mesh = Crags.far_hills(l)
		far.material_override = look.hills
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.add_child(far)
	if l.base_theme() == "burrow":
		var weave := MeshInstance3D.new()
		weave.name = "Roof"
		var wm := PlaneMesh.new()
		var spare := 80.0 if l.heightmap != "" else 0.0
		wm.size = Vector2(w + spare, d + spare)
		wm.flip_faces = true
		weave.mesh = wm
		weave.position = centre + Vector3(0, BurrowLook.CAVE_ROOF if l.heightmap != "" else Kit.WALL_HEIGHT + 0.8, 0)
		weave.material_override = BurrowLook.roof_material(Moods.of(l))
		weave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.add_child(weave)
	if l.base_theme() == "shrine" and not l.open_sky:
		var roof := MeshInstance3D.new()
		roof.name = "Roof"
		var rm := PlaneMesh.new()
		rm.size = Vector2(w, d)
		rm.flip_faces = true
		roof.mesh = rm
		roof.position = centre + Vector3(0, Kit.WALL_HEIGHT + 0.8, 0)
		roof.material_override = ShrineLook.roof_material(Moods.of(l))
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.add_child(roof)
		ShrineLook.add_shafts(l, geometry)


## Floor slab at its height plus a pillar down to 0 when raised.
static func _add_floor_like(
	groups: Dictionary, piece: String, fh: int, centre: Vector3, size: float
) -> void:
	_group_add(groups, piece, "%s_h%d" % [piece, fh], Transform3D(Basis.IDENTITY, centre + Vector3(0, fh, 0)))
	_add_pillar(groups, fh, centre, size)


static func _add_pillar(groups: Dictionary, fh: int, centre: Vector3, _size: float) -> void:
	if fh <= 0:
		return
	# Its top stays under the lowest dip of the jittered floor, or it would show through in lines.
	var basis := Basis.IDENTITY.scaled(Vector3(1.0, float(fh) - FLOOR_JITTER * 2.0, 1.0))
	_group_add(groups, "pillar", "pillar_h%d" % fh, Transform3D(basis, centre))


## Rotation of a ladder's rung mesh so the rungs sit on the `dir` face (built against north).
static func ladder_basis(dir: String) -> Basis:
	return Basis(Vector3.UP, float(RAMP_YAW.get(dir, 0.0)))


static func _group_add(groups: Dictionary, piece: String, key: String, t: Transform3D) -> void:
	if not groups.has(key):
		groups[key] = {"piece": piece, "transforms": []}
	(groups[key].transforms as Array).append(t)


## A group drawing a KayKit `mesh` (its own toon surfaces, no override).
static func _group_add_mesh(groups: Dictionary, key: String, mesh: Mesh, t: Transform3D) -> void:
	if mesh == null:
		return
	if not groups.has(key):
		groups[key] = {"piece": key, "mesh": mesh, "transforms": []}
	(groups[key].transforms as Array).append(t)


## The MultiMeshInstance3Ds for a group: one, or one per occupied square of a chunked group.
static func _instances(key: String, group: Dictionary, size: float, look: GroundLook = null) -> Array:
	if not group.has("chunk"):
		return [_multimesh_instance(key, group, size, look)]
	var step := float(group.chunk)
	var squares: Dictionary = {}
	for t in (group.transforms as Array):
		var o := (t as Transform3D).origin
		var sq := Vector2i(floori(o.x / step), floori(o.z / step))
		if not squares.has(sq):
			squares[sq] = []
		(squares[sq] as Array).append(t)
	var out: Array = []
	for sq in squares:
		var part := group.duplicate()
		part.transforms = squares[sq]
		var inst := _multimesh_instance("%s_%d_%d" % [key, sq.x, sq.y], part, size, look)
		var reach := float(group.get("reach", 0.0))
		if reach > 0.0:
			# The range is measured to the square's centre: allow for its half diagonal.
			inst.visibility_range_end = reach + step * 0.7
		if not bool(group.get("shadow", true)):
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(inst)
	return out


static func _multimesh_instance(key: String, group: Dictionary, size: float,
		look: GroundLook = null) -> MultiMeshInstance3D:
	var piece: String = group.piece
	var transforms: Array = group.transforms
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var model: Variant = group.get("mesh")
	mm.mesh = model if model is Mesh else Kit.mesh(piece, size)
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = key
	inst.multimesh = mm
	if look != null and piece in ["crag", "rock_face", "pillar", "crawl", "ramp", "earth_wall"]:
		inst.material_override = look.ground
		return inst
	if look != null and piece == "water":
		inst.material_override = look.water
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return inst
	if model is Mesh:
		return inst  # KayKit surfaces carry their own toon materials
	var colour_piece: String = "floor" if piece == "pillar" else piece
	var ink := not piece in ["tree_canopy", "tree_trunk"]
	inst.material_override = Kit.water_material() if piece == "water" else Toon.material(Kit.color(colour_piece), ink)
	if piece == "water":
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


static var _floor_boxes: Dictionary = {}
static var _wall_boxes: Dictionary = {}


## A wall cell's collision box of height `h` (the plain Kit wall shape at Kit.WALL_HEIGHT).
static func _wall_box(h: float, size: float) -> Shape3D:
	if is_equal_approx(h, Kit.WALL_HEIGHT):
		return Kit.shape("wall", size)
	var key := "%s|%s" % [h, size]
	if not _wall_boxes.has(key):
		var b := BoxShape3D.new()
		b.size = Vector3(size, h, size)
		_wall_boxes[key] = b
	return _wall_boxes[key]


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


static func _build_markers(l: LevelLayout, markers: Node3D, objects: Node3D, decor: Node3D = null,
		hf: HeightField = null) -> void:
	var all: Array = []
	for t in LevelLayout.marker_types():
		all.append_array(l.markers_of(t))
	var decor_groups: Dictionary = {}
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
		if LevelLayout.is_decor(str(m.type)):
			if decor != null:
				_make_decor(l, m, pos, decor, decor_groups, hf)
			continue
		var obj: Node3D = _make_object(l, m, pos, fh)
		if obj != null:
			obj.name = mid
			obj.position = pos
			objects.add_child(obj)
	if decor != null:
		for key in decor_groups:
			last_groups[key] = (decor_groups[key].transforms as Array).size()
			decor.add_child(_multimesh_instance(str(key), decor_groups[key], l.cell))


## Decoration (no gameplay). Rocks and logs are batched into MultiMeshes; lanterns, huts and
## shrine stones are small node groups.
static func _make_decor(l: LevelLayout, m: Dictionary, pos: Vector3, decor: Node3D, groups: Dictionary,
		hf: HeightField = null) -> void:
	var cell := _marker_cell(m)
	# On a heightmapped level, decor standing on a wall cell rides the hills (huts excepted: the
	# heightmap keeps hut cells flat and the terrain has no quad under them).
	if hf != null and not LevelLayout.solid_decor().has(str(m.type)) and str(l.cell_at(cell.x, cell.y).get("piece", "")) == "wall":
		pos += Vector3(0, wall_lift(l, hf, cell.x, cell.y), 0)
	var rng := scatter_rng(l, cell.x, cell.y, 7)
	match str(m.type):
		"rock":
			var sc := rng.randf_range(0.7, 1.4) * float(m.get("scale", 1.0))
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.8, sc))
			_group_add(groups, "decor_rock", "decor_rock", Transform3D(b, pos + Vector3(0, 0.15 * sc, 0)))
		"log":
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(0, 0, 1), PI / 2.0)
			_group_add(groups, "decor_log", "decor_log", Transform3D(b, pos + Vector3(0, 0.22, 0)))
		"lantern":
			var n := Node3D.new()
			n.name = str(m.id)
			n.position = pos
			var lit := bool(m.get("lit", true))
			var flame := LANTERN_FLAME if lit else LANTERN_UNLIT
			var model := Kit.model_mesh("halloween/lantern_standing.gltf")
			var glow_y := 1.55
			if model != null:
				# The KayKit standing lantern, 1.2 m, with the flame glowing inside it.
				var k := 1.2 / maxf(Kit.model_height(model), 0.01)
				_group_add_mesh(groups, "lantern_standing", model, Transform3D(Basis.from_scale(Vector3.ONE * k), pos))
				glow_y = 0.62
			else:
				n.add_child(_box_mesh(Vector3(0.1, 1.4, 0.1), Vector3(0, 0.7, 0), Color("#3e2f22")))
			var cage := _box_mesh(Vector3(0.2, 0.24, 0.2) if model != null else Vector3(0.3, 0.35, 0.3),
					Vector3(0, glow_y, 0), flame)
			cage.name = "Flame"
			cage.material_override = Toon.material(flame, model == null, flame if lit else Color.BLACK)
			n.add_child(cage)
			if lit:
				var light := OmniLight3D.new()
				light.light_color = LANTERN_FLAME
				light.omni_range = 4.0
				light.light_energy = 0.9
				light.position = Vector3(0, glow_y + 0.05, 0)
				n.add_child(light)
			decor.add_child(n)
		"balete", "well", "kalesa", "anito", "ruin", "campfire", "bangka", "bunting", \
		"giant_mushroom", "crystals", "acorn", "slipper", "matchbox", "spool", "spoon", "stall", \
		"duwende_house", "root_arch", "music_box", "button", "gears":
			var span := l.cell * float(clampi(int(m.get("size", 1)), 1, 3))
			var n := Landmarks.build(m, span, Moods.color(Moods.of(l), "tint") if l.theme != "dev" else Color.WHITE)
			n.name = str(m.id)
			n.position = pos + Vector3((span - l.cell) * 0.5, 0.0, (span - l.cell) * 0.5)
			n.rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
			decor.add_child(n)
		"hut":
			var sz := clampi(int(m.get("size", 1)), 1, 2)
			var fp := l.cell * float(sz) * 0.9
			var n := Node3D.new()
			n.name = str(m.id)
			n.position = pos + Vector3(float(sz - 1) * l.cell * 0.5, 0.0, float(sz - 1) * l.cell * 0.5)
			n.rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
			_add_kubo(n, fp)
			n.add_child(make_hut_roof(fp))
			Toon.join(n)
			n.add_child(make_hut_body(fp))
			decor.add_child(n)
		"fence":
			var broken := bool(m.get("broken", false)) or rng.randf() < 0.3
			var rel := "halloween/fence_broken.gltf" if broken else "halloween/fence.gltf"
			var fm := Kit.model_mesh(rel)
			if fm == null:
				_group_add(groups, "decor_log", "decor_log",
						Transform3D(Basis(Vector3.UP, _dir_yaw(m)) * Basis(Vector3(0, 0, 1), PI / 2.0), pos + Vector3(0, 0.22, 0)))
				return
			var k := l.cell / maxf(fm.get_aabb().size.x, 0.01)
			_group_add_mesh(groups, "fence_" + rel.get_file().get_basename(), fm,
					Transform3D(Basis(Vector3.UP, _dir_yaw(m)).scaled(Vector3(k, k, k)), pos))
		"grave":
			var rel := "halloween/grave_A.gltf" if rng.randf() < 0.5 else "halloween/gravestone.gltf"
			var gm := Kit.model_mesh(rel)
			if gm == null:
				_group_add(groups, "decor_rock", "decor_rock", Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.15, 0)))
				return
			var k := 0.5 * float(m.get("scale", 1.0))
			var yaw := _dir_yaw(m) + rng.randf_range(-0.2, 0.2)
			_group_add_mesh(groups, "grave_" + rel.get_file().get_basename(), gm,
					Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(k, k, k)), pos))
		"hint":
			_make_hint(l, m, pos, decor)
		"shrine_stone":
			var n := Node3D.new()
			n.name = str(m.id)
			n.position = pos
			n.add_child(_box_mesh(Vector3(0.6, 1.4, 0.35), Vector3(0, 0.7, 0), Color("#6a6a72")))
			var glow := _box_mesh(Vector3(0.18, 0.18, 0.18), Vector3(0, 1.55, 0), SPIRIT_LIGHT)
			glow.material_override = Toon.material(SPIRIT_LIGHT, false, SPIRIT_LIGHT)
			n.add_child(glow)
			decor.add_child(n)
		_:
			var span := l.cell * float(clampi(int(m.get("size", 1)), 1, 3))
			var n := WorldPacks.make_decor(l, m, span)
			if n == null:
				n = Landmarks.build(m, span, Moods.color(Moods.of(l), "tint") if l.theme != "dev" else Color.WHITE)
			n.name = str(m.id)
			n.position = pos + Vector3((span - l.cell) * 0.5, 0.0, (span - l.cell) * 0.5)
			n.rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
			decor.add_child(n)


## Plants tall enough to cast a shadow and to be seen from far off.
static func is_big_plant(kind: String) -> bool:
	return BurrowLook.BIG.has(kind) or WorldPacks.list("big_plants").has(kind)


## A puzzle hint (decor only, no collision, group `hints`): `glow` is a bobbing warm orb, `scratch`
## three dark slabs on the nearest wall face, `prints` four dark ovals stepping along `dir`.
static func _make_hint(l: LevelLayout, m: Dictionary, pos: Vector3, decor: Node3D) -> void:
	var n := Node3D.new()
	n.name = str(m.id)
	n.position = pos
	n.add_to_group("hints")
	var dark := Color("#1a1410")
	match str(m.get("kind", "glow")):
		"scratch":
			# Face the nearest wall cell (n/e/s/w); default to the marker's own dir.
			var cell := _marker_cell(m)
			var dirs := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}
			var face := str(m.get("dir", "n"))
			for d in ["n", "e", "s", "w"]:
				var c: Vector2i = cell + (dirs[d] as Vector2i)
				if str(l.cell_at(c.x, c.y).get("piece", "")) == "wall":
					face = d
					break
			var off: Vector2i = dirs.get(face, Vector2i(0, -1))
			var dist := l.cell * 0.5 - 0.03
			n.rotation.y = atan2(float(off.x), float(off.y))
			for k in 3:
				var slab := _box_mesh(Vector3(0.05, 0.6, 0.02), Vector3((float(k) - 1.0) * 0.18, 1.0, dist), dark)
				slab.rotation.z = deg_to_rad(-20.0)
				n.add_child(slab)
		"prints":
			n.rotation.y = _dir_yaw(m)
			for k in 4:
				var side := -1.0 if k % 2 == 0 else 1.0
				var oval := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.12
				cm.bottom_radius = 0.12
				cm.height = 0.01
				oval.mesh = cm
				oval.scale = Vector3(0.8, 1.0, 1.4)
				oval.position = Vector3(side * 0.12, 0.03, (float(k) - 1.5) * 0.4)
				oval.material_override = Toon.material(dark)
				n.add_child(oval)
		_:
			var orb := _box_mesh(Vector3(0.22, 0.22, 0.22), Vector3(0, 1.2, 0), LANTERN_FLAME)
			orb.name = "Orb"
			orb.material_override = Toon.material(LANTERN_FLAME, false, LANTERN_FLAME)
			n.add_child(orb)
			# Nodes aren't in the tree while building: start the bob the first time the orb enters
			# it (one-shot, so re-entering the tree doesn't stack another tween).
			orb.tree_entered.connect(func() -> void:
				var tw := orb.create_tween().set_loops()
				tw.tween_property(orb, "position:y", 1.3, 0.9).set_trans(Tween.TRANS_SINE)
				tw.tween_property(orb, "position:y", 1.1, 0.9).set_trans(Tween.TRANS_SINE),
					CONNECT_ONE_SHOT)
	decor.add_child(n)


## The yaw for a decor marker's `dir` (n/e/s/w) or `facing` (degrees).
static func _dir_yaw(m: Dictionary) -> float:
	var d := str(m.get("dir", ""))
	if d != "":
		return float(RAMP_YAW.get(d, 0.0))
	return deg_to_rad(float(m.get("facing", 0.0)))


## A bahay kubo's body: a woven box on bamboo stilts with a door, a lit window and a ladder.
static func _add_kubo(n: Node3D, fp: float) -> void:
	var deck := 0.55
	var tall := 1.65
	var walls := _box_mesh(Vector3(fp * 0.9, tall, fp * 0.9), Vector3(0, deck + tall * 0.5, 0), HUT_WALL)
	walls.name = "Walls"
	n.add_child(walls)
	n.add_child(_box_mesh(Vector3(fp, 0.12, fp), Vector3(0, deck, 0), HUT_WALL.darkened(0.35)))
	# Stilts, bands and steps are one mesh: a village of loose sticks is a lot of draw calls.
	var bamboo := MeshPen.new()
	var half := fp * 0.45
	for x: float in [-half, half]:
		for z: float in [-half, half]:
			bamboo.box(Vector3(x, (deck + tall) * 0.5, z), Vector3(0.13, deck + tall, 0.13), Color.WHITE)
	for k in 3:
		bamboo.box(Vector3(0, deck + 0.4 + 0.45 * k, 0), Vector3(fp * 0.9 + 0.03, 0.05, fp * 0.9 + 0.03), Color.WHITE)
	var front := fp * 0.45 + 0.02
	var door := _box_mesh(Vector3(0.6, 1.2, 0.04), Vector3(-fp * 0.16, deck + 0.62, front), Color("#1b1410"))
	door.name = "Door"
	n.add_child(door)
	var pane := _box_mesh(Vector3(0.42, 0.42, 0.04), Vector3(fp * 0.24, deck + 0.95, front), LANTERN_FLAME)
	pane.name = "Window"
	pane.material_override = Toon.material(LANTERN_FLAME, false, LANTERN_FLAME.darkened(0.25))
	n.add_child(pane)
	for k in 3:
		bamboo.box(Vector3(-fp * 0.16, 0.14 + 0.17 * k, front + 0.42 - 0.13 * k), Vector3(0.6, 0.06, 0.14), Color.WHITE)
	var frame := MeshInstance3D.new()
	frame.name = "Bamboo"
	frame.mesh = bamboo.commit(null)
	frame.material_override = Toon.material(Color("#9a8a52"))
	n.add_child(frame)


## A hut's nipa roof: a 4-sided thatch pyramid overhanging the walls by HUT_OVERHANG.
static func make_hut_roof(fp: float) -> MeshInstance3D:
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = (fp * 0.5 + HUT_OVERHANG) * sqrt(2.0)
	cm.height = 1.7
	cm.radial_segments = 4
	cm.rings = 1
	roof.mesh = cm
	roof.rotation.y = PI / 4.0  # square to the walls
	roof.position = Vector3(0, 2.1 + 0.85, 0)
	roof.material_override = Toon.material(HUT_ROOF)
	return roof


## A hut's solid box over its footprint `fp` (m), on the world and camera_block layers.
static func make_hut_body(fp: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "HutBody"
	body.collision_layer = BODY_LAYERS
	body.collision_mask = 0
	body.add_to_group("no_ledge")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(fp, HUT_HEIGHT, fp)
	cs.shape = box
	cs.position = Vector3(0, HUT_HEIGHT * 0.5, 0)
	body.add_child(cs)
	return body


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
			var nest: SpiritNest = WorkshopCore.new() if str(m.get("kind", "")) == "workshop_core" else SpiritNest.new()
			nest.setup(m)
			return nest
		"chest":
			var chest := Chest.new()
			chest.setup(m)
			return chest
		"npc":
			var npc := Npc.new()
			npc.setup(m)
			return npc
		"quest_item":
			var qi := QuestItem.new()
			qi.setup(m)
			return qi
		"trap":
			var trap := Trap.new()
			trap.setup(m)
			return trap
		"spirit_lantern_post":
			var post := SpiritLanternPost.new()
			post.setup(m)
			return post
		"lever":
			var lever := Lever.new()
			lever.setup(m)
			return lever
		"bounce":
			var cap := BounceCap.new()
			cap.setup(l, m)
			return cap
		"tool":
			var tool := ToolPickup.new()
			tool.setup(m)
			return tool
		"lift":
			var lift := CrystalLift.new()
			lift.setup(l, m)
			return lift
		"conveyor":
			var belt := Conveyor.new()
			belt.setup(l, m, pos)
			return belt
		"roller":
			var roller := GearRoller.new()
			roller.setup(l, m)
			return roller
		"glowbug":
			var bug := Glowbug.new()
			bug.setup(l, m)
			return bug
		"root_tunnel":
			var tunnel := RootTunnel.new()
			tunnel.setup(l, m)
			return tunnel
		"heart", "folklore", "secret", "key_item":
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
			var shrine := cp.build_visual()
			_area_shell(cp, size, Color("#e0a526"), not shrine)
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
	return WorldPacks.make_object(l, m, pos, fh)


## Area3D shell on the interact layer, with a small visible marker mesh.
static func _area_shell(area: Area3D, size: float, colour: Color, with_marker := true) -> void:
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = MASK_HERO
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size * 0.8, 2.0, size * 0.8)
	cs.shape = box
	cs.position = Vector3(0, 1.0, 0)
	area.add_child(cs)
	if with_marker:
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
