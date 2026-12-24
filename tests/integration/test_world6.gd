extends GutTest
## World 6's six layouts: valid for every hero, the promised pieces, and each one builds
## (mirrors test_world3.gd).

const WORLD6 := ["6-1", "6-2", "6-3", "6-4", "6-D", "6-B"]
const OUTDOORS := ["6-1", "6-2", "6-3", "6-4"]

var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _layout(id: String) -> LevelLayout:
	return LevelLayout.parse(Db.level(id))


func test_all_validate() -> void:
	for id in WORLD6:
		var l := _layout(id)
		var errors := LayoutValidator.validate(l)
		assert_eq(errors.size(), 0, "%s: %s" % [id, ", ".join(errors)])
		assert_eq(l.theme, "citadel" if id == "6-D" else "ash")
		assert_true(l.hints_required and l.extras_required, id)
		assert_between(l.markers_of("checkpoint").size(), 1 if id == "6-B" else 3, 5, "%s checkpoints" % id)
		for hero in Db.HERO_IDS:
			assert_true(l.markers_of("extra").any(func(m): return str(m.hero) == hero), "%s extra for %s" % [id, hero])
		assert_between(Playtime.estimate_minutes(l, "totoy"), float(Playtime.targets()[id][0]), float(Playtime.targets()[id][1]), id)


func test_every_name_is_real() -> void:
	for id in WORLD6:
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
	assert_eq(_layout("6-1").markers_of("corruption").size(), 3)
	assert_eq(_layout("6-2").markers_of("lava").size(), 1)
	var trials := {}
	for m in _layout("6-3").markers_of("seal"):
		trials[str(m.trial)] = true
	assert_eq(trials.size(), 6, "six seals, six different trials")
	assert_eq(str(_layout("6-4").marker("key").item), "citadel_key")
	assert_eq(str(_layout("6-D").marker("entry_gate").requires_item), "citadel_key")
	assert_eq(str(_layout("6-B").marker("seal_gift").item), DawnTrials.ITEM)
	assert_eq(_layout("6-B").markers_of("seal_point").size(), 3)
	var guides := 0
	var pages := 0
	for id in WORLD6:
		guides += _layout(id).markers_of("guide").size()
		pages += _layout(id).markers_of("relic").filter(func(m): return m.target == "journal_page").size()
	assert_eq(guides, 3)
	assert_eq(pages, 3)
	assert_eq(_layout("6-4").markers_of("relic").filter(func(m): return m.target == "village_banner").size(), 3)


func test_every_level_has_a_gated_fight_and_a_guarded_elite() -> void:
	for id in WORLD6:
		if id == "6-B":
			continue
		var l := _layout(id)
		assert_true(l.markers_of("encounter").any(func(m): return not (m.gates as Array).is_empty()), id)
		var elites := l.markers_of("enemy").filter(func(m): return bool(m.get("elite", false)))
		assert_gt(elites.size(), 0, "%s elite" % id)
		for e in elites:
			var near := l.markers_of("enemy").filter(func(m): return m.id != e.id and absi(int(m.at[0]) - int(e.at[0])) <= 6 and absi(int(m.at[1]) - int(e.at[1])) <= 6)
			assert_gte(near.size(), 2, "%s: %s has helpers" % [id, e.id])


## The seals can be broken in any order: none of them is behind another.
func test_seals_are_independent() -> void:
	var l := _layout("6-3")
	var gate := l.links.filter(func(p): return str((p as Array)[1]) == "six_gate")
	assert_eq(gate.size(), 6)
	for m in l.markers_of("seal"):
		assert_false(l.links.any(func(p): return str((p as Array)[1]) == str(m.id)))


func test_all_build() -> void:
	_real_save = Game.save
	for id in WORLD6:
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
