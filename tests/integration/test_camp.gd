extends GutTest
## The homepage clearing (Camp) and what stands in it (Campfire).

const SCREENS: Array[Vector2] = [Vector2(1280, 720), Vector2(1600, 720), Vector2(1280, 2275)]

var _real_save: SaveGame


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen["intro"] = true
	Game.reopen_map = false


func after_each() -> void:
	Game.save = _real_save


func _camp() -> Camp:
	var c := Camp.new()
	add_child_autofree(c)
	return c


func test_layout_parses_and_is_not_a_level() -> void:
	var l := LevelLayout.parse(Camp.layout_data())
	assert_eq(l.errors.size(), 0, str(l.errors))
	assert_eq(l.theme, "forest")
	assert_eq(Vector2i(l.width, l.depth), Vector2i(Camp.WIDTH, Camp.DEPTH))
	assert_false(FileAccess.file_exists("res://data/levels/camp.json"), "never listed with the levels")
	for type in LevelLayout.SOLID_DECOR:
		for m in l.markers_of(type):
			for dr in int(m.get("size", 1)):
				for dc in int(m.get("size", 1)):
					assert_eq(str(l.cell_at(int(m.at[0]) + dc, int(m.at[1]) + dr).piece), "wall", "%s stands off the clearing" % m.id)


func test_built_like_a_level() -> void:
	var c := _camp()
	for n in ["Environment", "moon", "SkyDome"]:
		assert_not_null(c.get_node_or_null(n), "%s from WorldSky" % n)
	assert_not_null(c.ambience)
	assert_not_null(c.world.get_node_or_null("Geometry/Terrain"), "hills behind the trees")
	assert_not_null(c.world.get_node_or_null("Geometry/ForestFloor_path"))
	assert_gt(c.world.get_node("Decor").get_child_count(), 4, "landmarks")


func test_fire_cell_sits_on_the_origin() -> void:
	var c := _camp()
	var at := c.world.position + c.layout.world_pos(Camp.FIRE_CELL.x, Camp.FIRE_CELL.y, 0.0)
	assert_almost_eq(at.length(), 0.0, 0.001)
	var ground := (c.world.get_node("Geometry/ForestFloor_path") as MeshInstance3D).material_override as ShaderMaterial
	assert_eq(ground.get_shader_parameter("mask_origin"), Vector2(c.world.position.x, c.world.position.z),
			"the trail mask moves with the ground")


func test_everyone_sits_on_open_ground() -> void:
	var c := _camp()
	var spots: Array = Lobby3D.SEAT_POS.values()
	spots.append_array([Lobby3D.ERMITANYO_POS, Lobby3D.TAO_POS])
	for p: Vector3 in spots:
		var g := p - c.world.position
		assert_true(c.layout.is_walkable(floori(g.x / Camp.CELL), floori(g.z / Camp.CELL)), "%s is in the clearing" % p)
		assert_lt(p.length(), Campfire.LIGHT_RANGE * 0.6, "%s is in the firelight" % p)


func test_scenery_has_no_colliders() -> void:
	var c := _camp()
	assert_eq(c.find_children("*", "CollisionObject3D", true, false).size(), 0)
	assert_eq(c.find_children("*", "NavigationRegion3D", true, false).size(), 0)


func test_campfire_parts() -> void:
	var f := Campfire.new()
	add_child_autofree(f)
	assert_not_null(f.light)
	for n in ["Pit", "Embers", "Flame0", "Flame1", "Flame2", "Sparks", "Smoke"]:
		assert_not_null(f.get_node_or_null(n), n)
	for i in 30:
		f._process(0.1)
		assert_between(f.light.light_energy, Campfire.LIGHT_ENERGY * (1.0 - Campfire.FLICKER) - 0.001,
				Campfire.LIGHT_ENERGY * (1.0 + Campfire.FLICKER) + 0.001)


func test_npcs_keep_their_pick_areas_and_props() -> void:
	var erm := Campfire.make_ermitanyo()
	add_child_autofree(erm)
	assert_eq(str(erm.get_node("Pick").get_meta("pick_id")), "ermitanyo")
	assert_eq(erm.find_children("Beard", "MeshInstance3D", true, false).size(), 1)
	var tao := Campfire.make_tao()
	add_child_autofree(tao)
	assert_eq(str(tao.get_node("Pick").get_meta("pick_id")), "tao")
	assert_not_null(tao.get_node_or_null("Cart/Model"))


## Right of the hero illustration (left ~38%), left of the menu icons (right ~90 px), on any screen.
func test_camera_frames_the_group() -> void:
	for size in SCREENS:
		var vp := SubViewport.new()
		vp.size = Vector2i(size)
		add_child_autofree(vp)
		var l := (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate() as Lobby3D
		vp.add_child(l)
		await wait_process_frames(2)  # the camera counts from the first drawn frame
		var people: Array = l.seats.values() + l.npcs.values()
		var xs: Array[float] = []
		for n: Node3D in people:
			var at := l.camera.unproject_position(n.global_position + Vector3.UP * 0.6)
			xs.append(at.x)
			assert_between(at.x, size.x * 0.4, size.x - 130.0, "%s at %s" % [n.name, size])
			assert_between(at.y, size.y * 0.2, size.y * 0.8, "%s at %s" % [n.name, size])
		xs.sort()
		for i in xs.size() - 1:
			assert_gt(xs[i + 1] - xs[i], 50.0, "nobody hides behind another at %s" % size)
