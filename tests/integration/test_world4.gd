extends GutTest
## World 4's six layouts: valid for every hero, the promised pieces, side work that adds up,
## and each one builds (mirrors test_world3.gd).

const WORLD4 := ["4-1", "4-2", "4-3", "4-4", "4-D", "4-B"]
const OUTDOORS := ["4-1", "4-2", "4-3", "4-4"]

var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _layout(id: String) -> LevelLayout:
	return LevelLayout.parse(Db.level(id))


func test_all_validate() -> void:
	for id in WORLD4:
		var l := _layout(id)
		var errors := LayoutValidator.validate(l)
		assert_eq(errors.size(), 0, "%s: %s" % [id, ", ".join(errors)])
		assert_eq(l.theme, "sanctuary" if id == "4-D" else "kapre_wood")
		assert_true(l.hints_required and l.extras_required, id)
		assert_between(l.markers_of("checkpoint").size(), 1 if id == "4-B" else 3, 5, "%s checkpoints" % id)
		for hero in Db.HERO_IDS:
			assert_true(l.markers_of("extra").any(func(m): return str(m.hero) == hero), "%s extra for %s" % [id, hero])
		assert_between(Playtime.estimate_minutes(l, "totoy"), float(Playtime.targets()[id][0]), float(Playtime.targets()[id][1]), id)


func test_every_name_is_real() -> void:
	for id in WORLD4:
		var l := _layout(id)
		assert_true(Db.dialogue().has(str(l.data.intro_dialogue)), "%s intro" % id)
		for m in l.markers_of("npc") + l.markers_of("key_item"):
			var d := str(m.get("dialogue", ""))
			assert_true(d == "" or Db.dialogue().has(d), "%s %s" % [id, d])
			assert_true(str(m.get("look", "")) == "" or not Db.look(str(m.look)).is_empty(), "%s look" % id)
			for q in (m.get("offers", []) as Array):
				assert_false(QuestBook.def(q).is_empty(), "quest %s" % q)
				assert_true(Db.dialogue().has(d + "_claimed"), "%s thanks the hero" % d)
		for m in l.markers_of("enemy"):
			assert_false(Db.enemy(str(m.kind)).is_empty(), "%s enemy %s" % [id, m.kind])
		for m in l.markers_of("folklore"):
			assert_true(Db.folklore().has(str(m.page)), "%s page %s" % [id, m.page])


func test_promised_pieces() -> void:
	var one := _layout("4-1")
	assert_eq(one.links.filter(func(p): return str(p[1]) == "wood_gate").size(), 2, "two lamps open the tree gate")
	assert_eq(one.markers_of("lost_folk").size(), 2)
	assert_eq(one.markers_of("root_bridge").size(), 1)
	var two := _layout("4-2").markers_of("firefly_lamp")
	assert_gte(two.size(), 12)
	assert_eq(two.filter(func(m): return str(m.get("target", "")) == "shrine_lamp").size(), 3)
	var three := _layout("4-3")
	assert_eq(three.markers_of("fire_vent").filter(func(m): return str(m.get("target", "")) == "root_vent").size(), 4)
	assert_eq(three.links.filter(func(p): return str(p[1]) == "ember_gate").size(), 2)
	var four := _layout("4-4")
	assert_eq(four.markers_of("watchtree").size(), 1)
	assert_eq(four.markers_of("smoke").size(), 1)
	assert_eq(str(four.marker("heart").item), "root_heart")
	assert_eq(str(_layout("4-D").marker("root_door").requires_item), "root_heart")
	assert_true(bool(_layout("4-D").marker("keeper_1").rest))
	assert_eq(str(_layout("4-B").marker("sigil_gift").item), SigilRoot.ITEM)
	for id in OUTDOORS:
		assert_eq(_layout(id).markers_of("sigil_root").size(), 1, "%s has a root to come back for" % id)


## Side work counts for a quest that exists, and there is enough of it.
func test_side_work_adds_up() -> void:
	var seen := {}
	for id in WORLD4:
		for m in (_layout(id).data.markers as Array):
			var target := str(m.get("target", ""))
			if target != "":
				assert_eq(str(QuestBook.def(str(m.quest)).goal.target), target, "%s %s" % [id, m.id])
				seen[str(m.quest)] = int(seen.get(str(m.quest), 0)) + 1
	for q in ["s_woodcutters", "s_shrine", "s_vents"]:
		assert_eq(int(seen.get(q, 0)), QuestBook.goal_count(q), q)


func test_locked_until_the_tikbalang_falls() -> void:
	var s := SaveGame.new()
	assert_false(Campaign.is_unlocked(s, "4-1"))
	for id in ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B", "2-1", "2-2", "2-3", "2-4", "2-D", "2-B", "3-1", "3-2", "3-3", "3-4", "3-D", "3-B"]:
		s.cleared[id] = true
	assert_true(Campaign.is_unlocked(s, "4-1"))
	assert_false(Campaign.is_unlocked(s, "4-B"))


func test_all_build() -> void:
	_real_save = Game.save
	for id in WORLD4:
		Game.save = SaveGame.new()
		Game.save.seen[str(Db.level(id).intro_dialogue)] = true
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
		add_child(level)
		level.load_level(id, "totoy")
		await wait_physics_frames(3)
		assert_eq(level.layout.id, id)
		assert_not_null(level.hero, "%s spawns the hero" % id)
		for e in get_tree().get_nodes_in_group("enemies"):
			assert_eq((e as Enemy).kind, str(level.layout.marker(str(e.name)).get("kind", (e as Enemy).kind)), "%s %s" % [id, e.name])
		level.queue_free()
		await wait_physics_frames(2)


## Far foes lose their small parts, never their shape, and nothing goes missing where it can see you.
func test_far_foes_keep_their_shape() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen[str(Db.level("4-3").intro_dialogue)] = true
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("4-3", "totoy")
	await wait_physics_frames(3)
	for e in get_tree().get_nodes_in_group("enemies"):
		var far := 0
		for m: MeshInstance3D in (e as Enemy).look().find_children("*", "MeshInstance3D", true, false):
			assert_gt(m.visibility_range_end, float(Db.enemy((e as Enemy).kind).get("aggro", 10.0)) + 6.0, str(e.name))
			if m.visibility_range_end > 40.0:
				far += 1
		assert_gte(far, 3, "%s keeps a shape far off" % e.name)
