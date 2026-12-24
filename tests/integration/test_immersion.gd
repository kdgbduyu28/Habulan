extends GutTest
## World 1 immersion pass: moods, sky, ground mask, plants, landmarks, ambient life and sound.

const WORLD1 := ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B"]
var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	Audio.ambience({})
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _tiny(extra: Dictionary = {}) -> LevelLayout:
	var d := {
		"id": "t_imm", "name": "T", "cell": 2.0, "kill_y": -10.0, "theme": "forest", "seed": 3,
		"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}, "~": {"piece": "water"},
			"=": {"piece": "floor", "h": 2}, " ": null},
		"grid": ["########", "#....~~#", "#....~~#", "#.==. ##", "########"],
		"path": [[1, 1], [2, 1]],
		"markers": [
			{"id": "start", "type": "start", "at": [1, 1]}, {"id": "exit", "type": "exit", "at": [4, 1]},
		],
		"links": [], "extras_required": false,
	}
	d.merge(extra, true)
	return LevelLayout.parse(d)


func _load(id: String) -> Level:
	if _real_save == null:
		_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen[str(Db.level(id).get("intro_dialogue", "x"))] = true
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(id, "totoy")
	return level


func test_every_mood_is_complete() -> void:
	var want: Array = Moods.MOODS["deep_night"].keys()
	for name in Moods.NAMES:
		assert_true(Moods.MOODS.has(name), name)
		for key in want:
			assert_true((Moods.MOODS[name] as Dictionary).has(key), "%s has %s" % [name, key])
	var more := WorldPacks.dict("moods")
	for name in more:
		for key in want + ["trees", "under", "floor"]:
			assert_true((more[name] as Dictionary).has(key), "%s has %s" % [name, key])


func test_unknown_mood_is_reported_and_falls_back() -> void:
	var l := _tiny({"mood": "noon"})
	assert_true(", ".join(l.errors).contains("unknown mood 'noon'"))
	assert_eq(Moods.of(l), Moods.MOODS["deep_night"])
	assert_eq(Moods.get_mood("", "dev"), {}, "dev rooms keep plain lighting")


func test_world1_levels_have_their_own_moods() -> void:
	var seen: Dictionary = {}
	for id in ["1-1", "1-2", "1-3", "1-4"]:
		seen[LevelLayout.parse(Db.level(id)).mood] = true
	assert_eq(seen.size(), 4, "four outdoor levels, four times of night")


func test_sky_follows_mood() -> void:
	var nodes := WorldSky.build(Moods.MOODS["dusk"])
	assert_eq(nodes.map(func(n: Node) -> String: return str(n.name)), ["Environment", "moon", "SkyDome"])
	var env := (nodes[0] as WorldEnvironment).environment
	assert_eq(env.fog_light_color, Color(Moods.MOODS["dusk"].fog))
	assert_lt((nodes[1] as DirectionalLight3D).basis.z.y * -1.0, 0.0, "the light points down")
	for n in nodes:
		n.free()


func test_sky_dir_compass() -> void:
	assert_true(Moods.sky_dir(90.0, 0.0).is_equal_approx(Vector3.RIGHT), "east is +X")
	assert_true(Moods.sky_dir(0.0, 0.0).is_equal_approx(Vector3.FORWARD), "north is -Z")


func test_ground_mask_channels() -> void:
	var img := GroundLook.mask_image(_tiny())
	assert_eq(img.get_size(), Vector2i(8, 5))
	assert_eq(img.get_pixel(1, 1).r, 1.0, "trail")
	assert_eq(img.get_pixel(0, 0).g, 1.0, "forest")
	assert_eq(img.get_pixel(5, 1).b, 1.0, "water")
	assert_eq(img.get_pixel(3, 2), Color(0, 0, 0, 0), "open grass")


func test_flora_meshes_exist_and_stay_light() -> void:
	for kind in Flora.TREES + Flora.UNDERGROWTH + Flora.COVER:
		var m := Flora.mesh(kind)
		assert_not_null(m, kind)
		var tris := (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		assert_between(tris, 1, 700 if Flora.TREES.has(kind) else 260, "%s has %d triangles" % [kind, tris])
	assert_null(Flora.mesh("cactus"))


func test_cover_keeps_off_gameplay_cells() -> void:
	var l := _tiny()
	var hits: Array = []
	GroundCover.scatter(l, true, func(kind: String, t: Transform3D, _reach: float) -> void:
		hits.append([kind, Vector2i(floori(t.origin.x / 2.0), floori(t.origin.z / 2.0))]))
	assert_gt(hits.size(), 10)
	for h in hits:
		assert_false(h[1] in [Vector2i(1, 1), Vector2i(4, 1)], "%s on a marker cell" % h[0])


func test_cliff_faces_every_drop() -> void:
	var faces := Crags.faces(_tiny(), null)
	assert_gt(faces.size(), 4)
	var deep := 0
	for f in faces:
		assert_gte(f.basis.y.length(), 0.5)
		if f.basis.y.length() >= Crags.RAVINE_DEPTH:
			deep += 1
	assert_gt(deep, 0, "the void cell gets ravine walls")


func test_landmark_on_open_ground_is_an_error() -> void:
	var bad := _tiny()
	bad = _tiny({"markers": [
		{"id": "start", "type": "start", "at": [1, 1]}, {"id": "exit", "type": "exit", "at": [4, 1]},
		{"id": "b", "type": "balete", "size": 2, "at": [2, 1]}]})
	assert_true(", ".join(LayoutValidator.validate(bad)).contains("balete 'b' covers walkable cell"))


func test_each_outdoor_level_has_landmarks_that_build() -> void:
	for id in ["1-1", "1-2", "1-3", "1-4"]:
		var l := LevelLayout.parse(Db.level(id))
		var root := LevelBuilder.build(l)
		var n := 0
		for type in ["balete", "well", "kalesa", "anito", "ruin", "campfire", "bangka", "bunting"]:
			for m in l.markers_of(type):
				n += 1
				var node := root.get_node_or_null("Decor/%s/Model" % m.id) as MeshInstance3D
				assert_not_null(node, "%s %s" % [id, m.id])
				if node != null:
					assert_gt(node.mesh.get_surface_count(), 0)
		assert_gte(n, 5, "%s has landmarks" % id)
		root.free()


func test_level_gets_sky_and_life_once() -> void:
	var level := _load("1-1")
	await wait_physics_frames(2)
	level.load_level("1-3", "totoy")
	await wait_physics_frames(2)
	assert_eq(level.find_children("SkyDome*", "MeshInstance3D", false, false).size(), 1, "one sky after a reload")
	assert_eq(level.find_children("Ambience*", "Node3D", false, false).size(), 1)
	var amb := level.get_node("Ambience") as Ambience
	assert_gt(amb.bird_count(), 5, "flocks by the trail")
	assert_gt(amb.eye_count(), 0, "eyes in the deep night")
	assert_eq(Audio.ambience_wanted("night"), float(Moods.MOODS["deep_night"].beds.night))


func test_river_grows_near_water() -> void:
	var amb := Ambience.new()
	add_child_autofree(amb)
	amb.setup(_tiny(), Moods.MOODS["river_mist"], null)
	assert_eq(amb.river_level(Vector3(11, 0, 3)), 1.0)
	assert_eq(amb.river_level(Vector3(200, 0, 3)), 0.0)


func test_ambience_beds_swap_and_stop() -> void:
	Audio.ambience({"night": 0.5, "wind": 0.2})
	Audio.ambience({"wind": 0.9})
	assert_eq(Audio.ambience_wanted("night"), 0.0, "the old bed fades out")
	assert_eq(Audio.ambience_wanted("wind"), 0.9)
	Audio.ambience_level("volcano", 1.0)
	assert_eq(Audio.ambience_wanted("volcano"), 0.0, "unknown beds are ignored")
	for bed in Audio.BEDS:
		assert_true(ResourceLoader.exists(Audio.AMBIENCE_DIR + bed + ".wav"), bed)


func test_world1_is_shaped() -> void:
	for id in WORLD1:
		assert_true(bool(Db.level(id).get("shaped", false)), "%s went through shape_level.py" % id)


func test_shrine_moonlight_keeps_off_gameplay_cells() -> void:
	var l := LevelLayout.parse(Db.level("1-D"))
	var cells := ShrineLook.shaft_cells(l)
	assert_between(cells.size(), 4, ShrineLook.MAX_SHAFTS)
	assert_eq(cells, ShrineLook.shaft_cells(l), "same every load")
	var bare := GroundCover.bare_cells(l)
	for at in cells:
		assert_false(bare.has(at), "%s is a gameplay cell" % at)
	var roofed := LevelBuilder.build(l)
	assert_not_null(roofed.get_node_or_null("Geometry/Shafts"))
	roofed.free()
	var open := LevelBuilder.build(LevelLayout.parse(Db.level("1-B")))
	assert_null(open.get_node_or_null("Geometry/Roof"), "the boss arena is open to the sky")
	assert_null(open.get_node_or_null("Geometry/Shafts"))
	open.free()


func test_pillars_stay_under_the_floor() -> void:
	var groups: Dictionary = {}
	LevelBuilder._add_pillar(groups, 2, Vector3.ZERO, 2.0)
	var t: Transform3D = groups["pillar_h2"].transforms[0]
	assert_lt(t.basis.y.y, 2.0 - LevelBuilder.FLOOR_JITTER, "no pillar top pokes through the jittered floor")


func test_camera_is_behind_the_hero_during_the_opening_dialogue() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("1-1", "totoy")
	await wait_process_frames(2)
	assert_true(get_tree().paused, "the intro pauses the level")
	var cam := level.follow_cam.camera.global_position
	assert_between(cam.distance_to(level.hero.global_position), 2.0, 9.0, "camera at %s" % cam)
	assert_gt(cam.y, level.hero.global_position.y)
