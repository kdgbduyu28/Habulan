extends GutTest
## World 3's six layouts: valid for every hero, the promised pieces, wind that can be waited out,
## and each one builds (mirrors test_world2.gd).

const WORLD3 := ["3-1", "3-2", "3-3", "3-4", "3-D", "3-B"]
const OUTDOORS := ["3-1", "3-2", "3-3", "3-4"]

var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _layout(id: String) -> LevelLayout:
	return LevelLayout.parse(Db.level(id))


func test_all_validate() -> void:
	for id in WORLD3:
		var l := _layout(id)
		var errors := LayoutValidator.validate(l)
		assert_eq(errors.size(), 0, "%s: %s" % [id, ", ".join(errors)])
		assert_eq(l.theme, "summit" if id == "3-D" else "mountain")
		assert_true(l.hints_required and l.extras_required, id)
		assert_between(l.markers_of("checkpoint").size(), 1 if id == "3-B" else 3, 5, "%s checkpoints" % id)
		for hero in Db.HERO_IDS:
			assert_true(l.markers_of("extra").any(func(m): return str(m.hero) == hero), "%s extra for %s" % [id, hero])
		assert_between(Playtime.estimate_minutes(l, "totoy"), float(Playtime.targets()[id][0]), float(Playtime.targets()[id][1]), id)


func test_every_name_is_real() -> void:
	for id in WORLD3:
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
	assert_eq(_layout("3-1").markers_of("clue").size(), 3)
	assert_eq(_layout("3-2").markers_of("swing_bridge").size(), 2)
	assert_eq(_layout("3-3").markers_of("tool").size(), 3)
	assert_eq(_layout("3-3").markers_of("switch").filter(func(m): return str(m.get("quest", "")) == "mountain_bell").size(), 3)
	assert_eq(_layout("3-4").markers_of("tool").size(), 3)
	assert_eq(str(_layout("3-4").marker("key").item), "summit_key")
	assert_eq(str(_layout("3-D").marker("entry_gate").requires_item), "summit_key")
	assert_eq(str(_layout("3-B").marker("hook_gift").item), HookAnchor.ITEM)
	assert_eq(_layout("3-B").markers_of("standing_stone").size(), 4)
	for id in OUTDOORS:
		assert_eq(_layout(id).markers_of("hook").size(), 1, "%s has a ledge to come back for" % id)


## A gust strong enough to carry the hero always leaves a lull to cross in.
func test_wind_can_be_waited_out() -> void:
	for id in WORLD3:
		for m in _layout(id).markers_of("wind"):
			assert_lt(float(m.speed), 5.5, "%s %s is weaker than a run" % [id, m.id])
			assert_gte(float(m.off), 2.0, "%s %s has lulls" % [id, m.id])


func test_locked_until_the_king_falls() -> void:
	var s := SaveGame.new()
	assert_false(Campaign.is_unlocked(s, "3-1"))
	for id in ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B", "2-1", "2-2", "2-3", "2-4", "2-D", "2-B"]:
		s.cleared[id] = true
	assert_true(Campaign.is_unlocked(s, "3-1"))
	assert_false(Campaign.is_unlocked(s, "3-B"))


func test_all_build() -> void:
	_real_save = Game.save
	for id in WORLD3:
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
