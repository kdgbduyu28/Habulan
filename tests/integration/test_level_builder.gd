extends GutTest
## LevelBuilder: layout dict -> node tree of placeholder pieces.

var _roots: Array[Node] = []


func after_each() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()


func _dict() -> Dictionary:
	return {
		"id": "t", "name": "T", "cell": 2.0, "kill_y": -10.0,
		"legend": {
			"#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
			"H": {"piece": "ladder", "dir": "n", "h": 2}, " ": null,
		},
		"grid": ["#####", "#.^.#", "#.H.#", "#####"],
		"markers": [
			{"id": "start", "type": "start", "at": [1, 1], "facing": 0},
			{"id": "blk1", "type": "block", "weight": "heavy", "at": [1, 2]},
			{"id": "cp1", "type": "checkpoint", "at": [3, 1]},
			{"id": "exit", "type": "exit", "at": [3, 2]},
		],
		"links": [],
	}


func _build(l: LevelLayout) -> Node3D:
	var root := LevelBuilder.build(l)
	_roots.append(root)
	return root


func test_builds_geometry_and_markers() -> void:
	var l := LevelLayout.parse(_dict())
	var root := _build(l)
	assert_eq(root.name, &"t")
	var geo := root.get_node("Geometry")
	assert_not_null(geo)
	var walls := 0
	for child in geo.get_children():
		if child is MultiMeshInstance3D and str(child.name).begins_with("wall"):
			walls += (child as MultiMeshInstance3D).multimesh.instance_count
	var expected := 0
	for r in l.depth:
		for c in l.width:
			if l.cell_at(c, r).get("piece", "") == "wall":
				expected += 1
	assert_eq(walls, expected)
	var start := root.get_node("Markers/start") as Marker3D
	assert_eq(start.position, l.world_pos(1, 1))


func test_floor_collision_per_cell() -> void:
	var l := LevelLayout.parse(_dict())
	var root := _build(l)
	var body := root.get_node("Geometry/FloorBody") as StaticBody3D
	var floors := 0
	for r in l.depth:
		for c in l.width:
			if l.cell_at(c, r).get("piece", "") == "floor":
				floors += 1
	var shapes := 0
	for child in body.get_children():
		if child is CollisionShape3D:
			shapes += 1
	assert_eq(shapes, floors)
	assert_eq(body.collision_layer, 1 | 64)


func test_ladder_area_has_top() -> void:
	var root := _build(LevelLayout.parse(_dict()))
	var ladder := root.get_node("Geometry/Ladder")
	assert_true(ladder.is_in_group("ladder"))
	assert_eq(float(ladder.get_meta("top_y")), 2.0)


func test_ladder_mesh_honours_dir() -> void:
	var want := {"n": Vector3(0, 0, -1), "e": Vector3(1, 0, 0), "s": Vector3(0, 0, 1), "w": Vector3(-1, 0, 0)}
	for dir in want:
		var d := _dict()
		(d.legend as Dictionary)["H"] = {"piece": "ladder", "dir": dir, "h": 2}
		var root := _build(LevelLayout.parse(d))
		var mmi := root.get_node("Geometry/ladder_h2") as MultiMeshInstance3D
		assert_eq(mmi.multimesh.instance_count, 2, "one segment per level")
		# The dummy renderer in headless runs drops MultiMesh rotations, so check the builder's basis.
		var face := LevelBuilder.ladder_basis(dir) * Vector3(0, 0, -1)
		assert_almost_eq(face.distance_to(want[dir]), 0.0, 0.001,
				"ladder '%s': the rungs sit on the %s face" % [dir, dir])


func test_block_marker_creates_pushable() -> void:
	var root := _build(LevelLayout.parse(_dict()))
	var blk := root.get_node("Objects/blk1")
	assert_true(blk is PushableBlock)
	assert_eq((blk as PushableBlock).weight, "heavy")
	assert_eq(blk.get_meta("weight"), "heavy")
	assert_true(root.get_node("Objects/cp1") is Checkpoint)
	assert_true(root.get_node("Objects/exit") is LevelExit)


func test_heavy_block_refuses_without_strength() -> void:
	var l := LevelLayout.parse(_dict())
	var root := _build(l)
	var blk := root.get_node("Objects/blk1") as PushableBlock
	var before := blk.position
	assert_false(blk.try_push(Vector3i(1, 0, 0), false, l))
	assert_eq(blk.position, before)


# --- Plan 4 Task 1: forest theme, bridges, water, decor -----------------------------------------


func _forest(seed_override: Variant = null) -> LevelLayout:
	var d: Dictionary = (Db.level("test-forest") as Dictionary).duplicate(true)
	if seed_override != null:
		d["seed"] = seed_override
	return LevelLayout.parse(d)


func _scatter_mmis(root: Node) -> Array:
	var out: Array = []
	for n in root.find_children("*", "MultiMeshInstance3D", true, false):
		var nm := str(n.name)
		if nm.begins_with("tree_") or nm.begins_with("rock_") or nm.begins_with("decor_"):
			out.append(n)
	return out


func test_bridge_walkable_and_solid() -> void:
	var l := _forest()
	assert_eq(LayoutValidator.validate(l).size(), 0, "the fixture validates: %s" % ", ".join(LayoutValidator.validate(l)))
	assert_true(l.is_walkable(4, 3), "a bridge cell is walkable")
	assert_false(l.is_walkable(3, 3), "a water cell is not")
	var root := _build(l)
	var body := root.get_node("Geometry/BridgeBody") as StaticBody3D
	assert_not_null(body, "bridges get a collision body")
	var shapes := 0
	for child in body.get_children():
		if child is CollisionShape3D:
			shapes += 1
			var cs := child as CollisionShape3D
			assert_almost_eq(cs.position.y + Kit.BRIDGE_THICKNESS * 0.5, 0.0, 0.001, "the slab top is the bridge's h")
	assert_eq(shapes, 2, "one floor slab per bridge cell")
	assert_eq(body.collision_layer, 1 | 64)
	# In a running level the hero stands on it.
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-forest", "totoy")
	await wait_physics_frames(2)
	level.hero.global_position = l.world_pos(4.0, 3.0) + Vector3.UP * 0.3
	level.hero.velocity = Vector3.ZERO
	await wait_physics_frames(30)
	assert_true(level.hero.is_on_floor(), "standing on the planks")
	assert_gt(level.hero.global_position.y, -0.1, "not falling through")
	assert_eq(level.hero.vitals.quarters, level.hero.vitals.max_quarters, "no fall-out on a bridge")


func test_water_is_fall_out() -> void:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-forest", "totoy")
	await wait_physics_frames(2)
	assert_not_null(level.world.get_node_or_null("Geometry/Water"), "a water zone is built")
	var full := level.hero.vitals.quarters
	var safe := level.layout.world_pos(2.0, 2.0)
	level.hero.last_safe = safe
	level.hero.global_position = level.layout.world_pos(5.0, 3.0) + Vector3.DOWN * 0.6
	level.hero.velocity = Vector3.ZERO
	await wait_physics_frames(4)
	assert_eq(level.hero.vitals.quarters, full - Level.FALL_QUARTERS, "one heart lost")
	assert_lt(level.hero.global_position.distance_to(safe), 0.6, "back on safe ground")
	assert_eq(level.result.damage_taken_q, Level.FALL_QUARTERS, "counts as damage, like void")


func test_forest_walls_use_multimesh() -> void:
	var l := _forest()
	var root := _build(l)
	var mmis := _scatter_mmis(root)
	assert_lte(mmis.size(), 9, "trees and rocks are batched per mesh type")
	var names: Array = []
	var trees := 0
	for n in mmis:
		names.append(str(n.name))
		if str(n.name).begins_with("tree_pine") or str(n.name).begins_with("tree_dead"):
			trees += (n as MultiMeshInstance3D).multimesh.instance_count
	assert_true(names.any(func(x: String) -> bool: return x.begins_with("tree_pine")), "KayKit pines")
	var cones := 0
	for n in mmis:
		if str(n.name) == "tree_canopy":
			cones = (n as MultiMeshInstance3D).multimesh.instance_count
	assert_has(names, "rock_face", "walls between floors of two heights read as rock")
	assert_has(names, "decor_rock")
	assert_has(names, "decor_log")
	var walls := 0
	var cliffs := 0
	var huts := LevelBuilder.hut_cells(l)
	for r in l.depth:
		for c in l.width:
			# A wall cell under a hut draws ground, not trees (Polish Task 3).
			if l.cell_at(c, r).get("piece", "") == "wall" and not huts.has(Vector2i(c, r)):
				walls += 1
				if LevelBuilder.is_cliff(l, c, r):
					cliffs += 1
	var rocks := root.get_node("Geometry/rock_face") as MultiMeshInstance3D
	assert_eq(rocks.multimesh.instance_count, cliffs)
	assert_between(trees + cones, (walls - cliffs) * 2, (walls - cliffs) * 3, "2-3 trees per wall cell")
	# Pines only near walkable ground; deep forest cells use the cheap cones.
	var near := 0
	for r in l.depth:
		for c in l.width:
			if l.cell_at(c, r).get("piece", "") == "wall" and not huts.has(Vector2i(c, r)) \
					and not LevelBuilder.is_cliff(l, c, r) \
					and LevelBuilder.near_walkable(l, c, r, LevelBuilder.PINE_REACH):
				near += 1
	assert_between(trees, near * 2, near * 3, "KayKit pines on near cells only")
	# No per-tree nodes: Geometry holds only batched meshes, bodies, areas and a few planes.
	var meshes := 0
	for n in root.get_node("Geometry").get_children():
		assert_false(str(n.name).begins_with("Tree"), "no per-tree node")
		if n is MeshInstance3D:
			meshes += 1
	assert_lte(meshes, 4, "merged floor meshes plus the abyss and mist")
	assert_not_null(root.get_node_or_null("Geometry/ForestFloor_path"), "path cells use the path colour")
	assert_not_null(root.get_node_or_null("Geometry/ForestFloor_grass"))
	assert_not_null(root.get_node_or_null("Geometry/Abyss"), "void draws as a dark abyss")
	assert_not_null(root.get_node_or_null("Decor/lamp1"), "lantern decor")
	assert_not_null(root.get_node_or_null("Decor/hut1"), "hut decor on a wall cell")
	assert_null(root.get_node_or_null("Objects/rock1"), "decor is not a puzzle object")
	assert_eq(LayoutValidator.validate(l).size(), 0, "decor markers on walls are fine")


func test_hut_has_collision() -> void:
	var l := _forest()
	assert_true(LevelBuilder.hut_cells(l).has(Vector2i(9, 6)), "hut1 covers its wall cell")
	var root := _build(l)
	var body := root.get_node_or_null("Decor/hut1/HutBody") as StaticBody3D
	assert_not_null(body, "a hut is solid")
	assert_eq(body.collision_layer, LevelBuilder.LAYER_WORLD | LevelBuilder.LAYER_CAMERA_BLOCK,
			"on the world and camera_block layers")
	assert_eq(body.collision_mask, 0)
	assert_true(body.is_in_group("no_ledge"), "not a ledge to climb")
	var cs := body.get_child(0) as CollisionShape3D
	assert_not_null(cs)
	var box := cs.shape as BoxShape3D
	assert_almost_eq(box.size.x, l.cell * 0.9, 0.001, "over its footprint")
	assert_almost_eq(box.size.z, l.cell * 0.9, 0.001)
	assert_almost_eq(cs.position.y, LevelBuilder.HUT_HEIGHT * 0.5, 0.001, "standing on the ground")
	# Every World 1 hut stands on wall cells.
	var hamlet := LevelLayout.parse(Db.level("1-4"))
	var cells := LevelBuilder.hut_cells(hamlet)
	assert_gt(cells.size(), 6, "the 1-4 huts")
	for c in cells:
		assert_eq(str(hamlet.cell_at(c.x, c.y).get("piece", "")), "wall", "1-4 hut cell %s is a wall" % str(c))
	# A size-2 hut is solid over both of its cells.
	var big := LevelBuilder.make_hut_body(l.cell * 2.0 * 0.9)
	assert_almost_eq(((big.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.x, l.cell * 1.8, 0.001)
	big.free()


func test_forest_theme_is_deterministic() -> void:
	# The builder's own transforms (headless MultiMeshes drop theirs).
	var la := _forest()
	var lb := _forest()
	var lc := _forest(999)
	var same := true
	var differs := false
	for r in la.depth:
		for c in la.width:
			if la.cell_at(c, r).get("piece", "") != "wall":
				continue
			var ta := LevelBuilder.pine_transforms(la, c, r)
			var tb := LevelBuilder.pine_transforms(lb, c, r)
			var tc := LevelBuilder.pine_transforms(lc, c, r)
			if ta.size() != tb.size():
				same = false
			else:
				for i in ta.size():
					if str(ta[i][0]) != str(tb[i][0]) or not (ta[i][1] as Transform3D).is_equal_approx(tb[i][1]):
						same = false
			if ta.size() != tc.size():
				differs = true
			else:
				for i in ta.size():
					if not (ta[i][1] as Transform3D).is_equal_approx(tc[i][1]):
						differs = true
	assert_true(same, "the same seed gives the same tree transforms")
	var l := _forest()
	assert_eq(LevelBuilder.corner_jitter(l, 3, 2, 0), LevelBuilder.corner_jitter(_forest(), 3, 2, 0), "floor jitter too")
	assert_between(LevelBuilder.corner_jitter(l, 3, 2, 0), -LevelBuilder.FLOOR_JITTER, LevelBuilder.FLOOR_JITTER)
	assert_true(differs, "another seed scatters differently")


# --- World 1 level pass Task 2: forest hills --------------------------------------------------


## test-forest with a white heightmap (written to user://) switched on.
func _hilly(white := true) -> LevelLayout:
	var d: Dictionary = (Db.level("test-forest") as Dictionary).duplicate(true)
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE if white else Color.BLACK)
	img.save_png("user://t_height.png")
	d["heightmap"] = "user://t_height.png"
	return LevelLayout.parse(d)


func test_terrain_node_only_with_heightmap() -> void:
	assert_null(_build(_forest()).get_node_or_null("Geometry/Terrain"), "no heightmap, no terrain")
	var root := _build(_hilly())
	var terrain := root.get_node_or_null("Geometry/Terrain") as MeshInstance3D
	assert_not_null(terrain, "heightmap adds Terrain")
	assert_eq(terrain.mesh.get_surface_count(), 1)


func test_tree_stands_on_hill() -> void:
	# A 7x7 forest with one floor cell in a corner, so most walls are deep forest.
	var grid: Array = []
	for r in 7:
		grid.append(".######" if r == 0 else "#######")
	var d := {
		"id": "t_hill", "name": "T", "cell": 2.0, "kill_y": -10.0, "theme": "forest", "seed": 1,
		"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}},
		"grid": grid,
		"markers": [{"id": "start", "type": "start", "at": [0, 0], "facing": 0}],
		"links": [],
		"heightmap": "user://t_height.png",
	}
	_hilly()  # writes the all-white PNG
	var l := LevelLayout.parse(d)
	var hf := HeightField.load_for(l)
	assert_not_null(hf)
	var huts := LevelBuilder.hut_cells(l)
	var checked := 0
	for r in l.depth:
		for c in l.width:
			if str(l.cell_at(c, r).get("piece", "")) != "wall" or huts.has(Vector2i(c, r)):
				continue
			if LevelBuilder.near_walkable(l, c, r, 1):
				continue
			for t in LevelBuilder.tree_transforms(l, c, r, hf):
				checked += 1
				assert_gte(((t as Array)[0] as Transform3D).origin.y, 8.0 - 0.01, "tree on the hilltop")
	assert_gt(checked, 0, "some deep forest cell was checked")


func test_terrain_vertex_count() -> void:
	var l := _hilly()
	var hf := HeightField.load_for(l)
	var huts := LevelBuilder.hut_cells(l)
	var walls := 0
	for r in l.depth:
		for c in l.width:
			if str(l.cell_at(c, r).get("piece", "")) == "wall" and not huts.has(Vector2i(c, r)):
				walls += 1
	var arrays := LevelBuilder.terrain_mesh(l, hf).surface_get_arrays(0)
	assert_eq((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 6 * walls)


func test_wall_top_counts_ladder_top() -> void:
	# A ladder's walkable top is base + h, not its base: the wall beside an h2 ladder from h1
	# grows to 3 + 3 m.
	var d := _dict()
	d.legend["H"] = {"piece": "ladder", "dir": "n", "h": 2, "base": 1}
	var l := LevelLayout.parse(d)
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 2, 3), Kit.WALL_HEIGHT + 3.0, 0.001,
			"wall south of the ladder (2,2) counts its top")
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 2, 0), Kit.WALL_HEIGHT + 1.0, 0.001,
			"wall by the h1 floor only")


func test_decor_on_wall_rides_the_hill() -> void:
	# Lanterns and shrine stones on wall cells sit on the terrain, like rocks and logs do.
	var grid: Array = []
	for r in 7:
		grid.append(".######" if r == 0 else "#######")
	var d := {
		"id": "t_hill_decor", "name": "T", "cell": 2.0, "kill_y": -10.0, "theme": "forest", "seed": 1,
		"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}},
		"grid": grid,
		"markers": [
			{"id": "start", "type": "start", "at": [0, 0], "facing": 0},
			{"id": "hill_lamp", "type": "lantern", "at": [3, 3]},
			{"id": "hill_stone", "type": "shrine_stone", "at": [4, 4]},
		],
		"links": [],
		"heightmap": "user://t_height.png",
	}
	_hilly()  # writes the all-white PNG
	var l := LevelLayout.parse(d)
	var hf := HeightField.load_for(l)
	var root := _build(l)
	for id in ["hill_lamp", "hill_stone"]:
		var n := root.get_node("Decor/" + id) as Node3D
		var at := LevelBuilder._marker_cell(l.marker(id))
		var lift := LevelBuilder.wall_lift(l, hf, at.x, at.y)
		assert_gt(lift, 1.0, "%s's cell is up a hill" % id)
		assert_gte(n.position.y, lift - 0.01, "%s stands on the hill" % id)


func test_hint_decor_built() -> void:
	var d := _dict()
	(d.markers as Array).append_array([
		{"id": "h_glow", "type": "hint", "kind": "glow", "at": [1, 1]},
		{"id": "h_scratch", "type": "hint", "kind": "scratch", "at": [1, 2]},
		{"id": "h_prints", "type": "hint", "kind": "prints", "dir": "e", "at": [3, 1]},
	])
	var root := _build(LevelLayout.parse(d))
	var n := 0
	for c in root.get_node("Decor").get_children():
		if c.is_in_group("hints"):
			n += 1
	assert_eq(n, 3, "one node per hint kind in the hints group")


func test_wall_collision_clears_raised_floors() -> void:
	# Level pass R10: from an h2 floor a jump (~1.33 m) would clear a 3 m wall. The wall's box
	# grows by the highest neighbouring floor; one touching only h0 floors stays 3 m.
	var d := _dict()
	d.legend["="] = {"piece": "floor", "h": 2}
	d.grid = ["#######", "#.#=..#", "#.#...#", "#######"]
	var l := LevelLayout.parse(d)
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 2, 0), Kit.WALL_HEIGHT + 2.0, 0.001,
			"a wall touching an h2 floor is 5 m")
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 2, 1), 5.0, 0.001, "diagonal/side h2 counts")
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 0, 1), Kit.WALL_HEIGHT, 0.001,
			"a wall touching only h0 floors stays 3 m")
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 0, 0), Kit.WALL_HEIGHT, 0.001)
	assert_almost_eq(LevelBuilder.wall_collision_height(l, 2, 0), l.wall_top(2, 0), 0.001,
			"collision and the solver's sight line share LevelLayout.wall_top")
	var root := _build(l)
	var body := root.get_node("Geometry/WallBody") as StaticBody3D
	var tallest := 0.0
	for child in body.get_children():
		var cs := child as CollisionShape3D
		if cs == null:
			continue
		var box := cs.shape as BoxShape3D
		tallest = maxf(tallest, box.size.y)
		assert_almost_eq(cs.position.y - box.size.y / 2.0, 0.0, 0.001, "every wall box stands on y 0")
		assert_almost_eq(box.size.x, l.cell, 0.001, "full cell footprint")
	assert_almost_eq(tallest, 5.0, 0.001, "the walls by the h2 floor are 5 m tall")


func test_terrain_blocks_only_the_camera() -> void:
	assert_null(_build(_forest()).get_node_or_null("Geometry/Terrain/TerrainCameraBody"), "no heightmap, no body")
	var body := _build(_hilly()).get_node_or_null("Geometry/Terrain/TerrainCameraBody") as StaticBody3D
	assert_not_null(body, "the hills have a camera body")
	assert_eq(body.collision_layer, LevelBuilder.LAYER_CAMERA_BLOCK, "camera layer only, not the world")
	assert_eq(body.collision_mask, 0)
	var cs := body.get_child(0) as CollisionShape3D
	assert_true(cs.shape is ConcavePolygonShape3D)
	assert_gt((cs.shape as ConcavePolygonShape3D).get_faces().size(), 0)
