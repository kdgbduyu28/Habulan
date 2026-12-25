extends GutTest
## Art pass Task 5: World 1 dressed with KayKit pieces (Kit.model_mesh). Builds layouts without
## adding them to the tree; the roots are freed after each test.

var _roots: Array[Node] = []


func after_each() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()


func _build(id: String) -> Node3D:
	var root := LevelBuilder.build(LevelLayout.parse(Db.level(id)))
	_roots.append(root)
	return root


func test_model_mesh_loads_and_caches() -> void:
	var m := Kit.model_mesh("halloween/tree_pine_yellow_large.gltf")
	assert_not_null(m, "a KayKit mesh")
	assert_same(Kit.model_mesh("halloween/tree_pine_yellow_large.gltf"), m, "cached")
	assert_not_null(m.surface_get_material(0) as ShaderMaterial)
	assert_eq((m.surface_get_material(0) as ShaderMaterial).shader, Toon.TOON_SHADER, "on the toon shader")
	assert_null(Kit.model_mesh("halloween/no_such_piece.gltf"), "a bad path is null, no error")
	assert_null(Kit.model_mesh("halloween/fence.gltf", "NoSuchNode"), "and so is a bad node")
	assert_not_null(Kit.model_mesh("dungeon/chest.glb", "chest_lid"), "a named node")


func test_forest_walls_are_local_trees() -> void:
	_build("1-1")
	var keys: Array = LevelBuilder.last_groups.keys()
	var trees := 0
	for kind in Flora.TREES:
		trees += int(LevelBuilder.last_groups.get("flora_" + kind, 0))
	assert_gt(trees, 100, "the forest walls are full trees")
	assert_true(keys.has("flora_bamboo") and keys.has("flora_broadleaf_a"), "more than one kind")
	assert_false(keys.any(func(k: Variant) -> bool: return str(k).begins_with("tree_pine")), "no pines")
	# Performance budget: full trees only near walkable ground (deep forest = cheap crowns).
	assert_lt(trees, 1100, "1-1 keeps its tree count phone-friendly")
	assert_true(keys.any(func(k: Variant) -> bool: return str(k).begins_with("fence_")), "the camp fences")


func test_hut_visual_has_roof() -> void:
	var root := _build("1-4")
	var hut := root.get_node_or_null("Decor/hut_lola")
	assert_not_null(hut)
	var whole := hut.get_node_or_null("Joined") as MeshInstance3D
	assert_not_null(whole, "walls, stilts, door and roof are one mesh")
	assert_gt(whole.mesh.get_aabb().end.y, 3.5, "with the nipa roof on top")
	var roof := LevelBuilder.make_hut_roof(1.0)
	assert_eq((roof.mesh as CylinderMesh).radial_segments, 4, "four-sided")
	roof.free()
	assert_eq(hut.find_children("*", "MeshInstance3D", true, false).size(), 2, "only the lit window apart")
	assert_not_null(hut.get_node_or_null("HutBody"), "collision unchanged")


func test_checkpoint_shrine_mesh() -> void:
	var root := _build("1-1")
	var cp := root.get_node("Objects/cp1") as Checkpoint
	assert_not_null(cp.shrine(), "the checkpoint is a candle shrine")
	assert_same(cp.shrine().mesh, Kit.model_mesh(Checkpoint.SHRINE))
	var unlit := cp.shrine().material_override as ShaderMaterial
	assert_not_null(unlit)
	assert_null(unlit.next_pass, "no outline hull: the hero walks through the shrine and the camera must not go black")
	assert_lte(cp.shrine().get_aabb().size.x * cp.shrine().scale.x, Checkpoint.SHRINE_MAX_WIDTH + 0.01, "small footprint")
	assert_lte((unlit.get_shader_parameter("emission") as Color).r, 0.01, "unlit")
	cp.activate()
	var mat := cp.shrine().material_override as ShaderMaterial
	assert_not_null(mat, "lit when reached")
	assert_gt((mat.get_shader_parameter("emission") as Color).r, 0.1, "the candles glow")


func test_shrine_theme_uses_dungeon_pieces() -> void:
	_build("1-D")
	var keys: Array = LevelBuilder.last_groups.keys()
	assert_true(keys.has("shrine_wall"), "dungeon wall panels")
	assert_true(keys.has("shrine_floor"), "dungeon floor tiles")
	assert_true(keys.any(func(k: Variant) -> bool: return str(k).begins_with("grave_")), "graves on the approach")


func test_world1_validates() -> void:
	for id in ["1-1", "1-2", "1-3", "1-4", "1-B", "1-D"]:
		var errors := LayoutValidator.validate(LevelLayout.parse(Db.level(id)))
		assert_eq(errors.size(), 0, "%s: %s" % [id, ", ".join(errors)])
