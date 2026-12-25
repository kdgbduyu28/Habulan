extends GutTest
## World 2's six layouts: valid for every hero, the promised pieces, relief, variety, and each one
## builds (mirrors test_world1.gd).

const WORLD2 := ["2-1", "2-2", "2-3", "2-4", "2-D", "2-B"]
const CAVES := ["2-1", "2-2", "2-3", "2-4"]

var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _layout(id: String) -> LevelLayout:
	return LevelLayout.parse(Db.level(id))


func test_all_validate() -> void:
	for id in WORLD2:
		var l := _layout(id)
		var errors := LayoutValidator.validate(l)
		assert_eq(errors.size(), 0, "%s: %s" % [id, ", ".join(errors)])
		assert_eq(l.theme, "burrow")
		assert_true(l.hints_required and l.extras_required, id)
		assert_false(str(l.data.get("notes", "")).is_empty(), id)
		var limit := Vector2i(88, 48) if CAVES.has(id) else (Vector2i(24, 24) if id == "2-B" else Vector2i(48, 48))
		assert_true(l.width <= limit.x and l.depth <= limit.y, "%s size" % id)
		assert_between(l.markers_of("checkpoint").size(), 1 if id == "2-B" else 3, 5, "%s checkpoints" % id)
		for hero in Db.HERO_IDS:
			assert_true(l.markers_of("extra").any(func(m): return str(m.hero) == hero), "%s extra for %s" % [id, hero])


func test_every_name_is_real() -> void:
	for id in WORLD2:
		var l := _layout(id)
		assert_true(Db.dialogue().has(str(l.data.intro_dialogue)), "%s intro" % id)
		for m in l.markers_of("npc") + l.markers_of("key_item"):
			var d := str(m.get("dialogue", ""))
			assert_true(d == "" or Db.dialogue().has(d), "%s %s" % [id, d])
			for q in (m.get("offers", []) as Array):
				assert_false(QuestBook.def(q).is_empty(), "quest %s" % q)
		for m in l.markers_of("enemy"):
			assert_false(Db.enemy(str(m.kind)).is_empty(), "%s enemy %s" % [id, m.kind])
		for m in l.markers_of("folklore"):
			assert_true(Db.folklore().has(str(m.page)), "%s page %s" % [id, m.page])


func test_promised_pieces() -> void:
	assert_eq(_layout("2-2").markers_of("glowbug").size(), 3)
	assert_eq(_layout("2-3").markers_of("tool").size(), 3)
	assert_eq(_layout("2-4").markers_of("tool").size(), 3)
	assert_eq(_layout("2-4").markers_of("lift").size(), 1)
	assert_eq(str(_layout("2-4").marker("key").item), "workshop_key")
	assert_eq(str(_layout("2-D").marker("entry_gate").requires_item), "workshop_key")
	assert_eq(str(_layout("2-D").marker("core").kind), "workshop_core")
	assert_string_contains(str(_layout("2-B").data.notes), "BALANCE NOTE")
	assert_eq(str(_layout("2-B").marker("charm_gift").item), Loadout.BURROW_CHARM)


func test_caves_have_relief() -> void:
	for id in CAVES:
		var l := _layout(id)
		assert_ne(l.heightmap, "")
		var hs := {}
		var bridge := false
		for r in l.depth:
			for c in l.width:
				if l.is_walkable(c, r):
					hs[int(l.cell_at(c, r).get("h", 0))] = true
					bridge = bridge or str(l.cell_at(c, r).piece) == "bridge"
		assert_true(hs.has(0) and hs.keys().max() >= 2, "%s climbs" % id)
		assert_true(bridge, "%s has planks over a pit" % id)


func test_fights() -> void:
	for id in WORLD2.slice(0, 5):
		var l := _layout(id)
		assert_true(l.markers_of("encounter").any(func(e): return not (e.gates as Array).is_empty()), "%s locks a fight in" % id)
		var ok := false
		for m in l.markers_of("enemy"):
			if not bool(m.get("elite", false)):
				continue
			var at := LayoutValidator.cell_of(m)
			var near := l.markers_of("enemy").filter(func(o):
				var d := LayoutValidator.cell_of(o) - at
				return o.id != m.id and maxi(absi(d.x), absi(d.y)) <= 4)
			ok = ok or near.size() >= 2
		assert_true(ok, "%s has an elite with helpers" % id)


func test_playtime() -> void:
	for id in WORLD2:
		var t := Playtime.estimate_minutes(_layout(id), "totoy")
		assert_between(t, float(Playtime.TARGETS[id][0]), float(Playtime.TARGETS[id][1]), id)


func test_all_build() -> void:
	_real_save = Game.save
	for id in WORLD2:
		Game.save = SaveGame.new()
		Game.save.seen[str(Db.level(id).intro_dialogue)] = true
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
		add_child(level)
		level.load_level(id, "totoy")
		await wait_physics_frames(3)
		assert_eq(level.layout.id, id)
		assert_not_null(level.hero, "%s spawns the hero" % id)
		assert_null(level.dialogue_box, "%s plays no seen intro" % id)
		level.queue_free()
		await wait_physics_frames(2)


## An opening dialogue pauses the level before physics runs: the camera must still be outside
## the walls behind the hero.
func test_opening_camera_is_clear_of_walls() -> void:
	var ids: Array[String] = []
	for w in range(1, 7):
		for n in ["1", "2", "3", "4", "D", "B"]:
			ids.append("%d-%s" % [w, n])
	for id in ids:
		var l := _layout(id)
		var start := l.markers_of("start")[0] as Dictionary
		var at := start.at as Vector2i if start.at is Vector2i else Vector2i(int(start.at[0]), int(start.at[1]))
		var from := l.world_pos(at.x, at.y) + Vector3(0, 1.3, 0)
		var back := Vector3(0, 0.26, 0.97).rotated(Vector3.UP, deg_to_rad(float(start.get("facing", 0.0))))
		var d := FollowCamera.clear_distance(l, from, back, 5.5)
		var end := from + back * d
		var cell := l.cell_at(floori(end.x / l.cell), floori(end.z / l.cell))
		var solid := str(cell.get("piece", "")) == "wall" and (l.heightmap == ""
				or LevelBuilder.is_rock_wall(l, floori(end.x / l.cell), floori(end.z / l.cell)))
		assert_false(solid, "%s opens with a clear view" % id)
		assert_gt(d, 1.0, "%s: the camera is not inside the hero" % id)
