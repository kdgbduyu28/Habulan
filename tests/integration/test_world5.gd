extends GutTest
## World 5's six layouts: valid for every hero, the promised pieces, water that can always be
## drained, and each one builds (mirrors test_world3.gd).

const WORLD5 := ["5-1", "5-2", "5-3", "5-4", "5-D", "5-B"]
const OUTDOORS := ["5-1", "5-2", "5-3", "5-4"]
const EARLIER := ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B", "2-1", "2-2", "2-3", "2-4", "2-D", "2-B",
	"3-1", "3-2", "3-3", "3-4", "3-D", "3-B", "4-1", "4-2", "4-3", "4-4", "4-D", "4-B"]

var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _layout(id: String) -> LevelLayout:
	return LevelLayout.parse(Db.level(id))


func test_all_validate() -> void:
	for id in WORLD5:
		var l := _layout(id)
		var errors := LayoutValidator.validate(l)
		assert_eq(errors.size(), 0, "%s: %s" % [id, ", ".join(errors)])
		assert_eq(l.theme, "sunken" if id == "5-D" else "village")
		assert_true(l.hints_required and l.extras_required, id)
		assert_between(l.markers_of("checkpoint").size(), 1 if id == "5-B" else 3, 5, "%s checkpoints" % id)
		for hero in Db.HERO_IDS:
			assert_true(l.markers_of("extra").any(func(m): return str(m.hero) == hero), "%s extra for %s" % [id, hero])
		assert_between(Playtime.estimate_minutes(l, "totoy"), float(Playtime.targets()[id][0]), float(Playtime.targets()[id][1]), id)


func test_every_name_is_real() -> void:
	for id in WORLD5:
		var l := _layout(id)
		assert_true(Db.dialogue().has(str(l.data.intro_dialogue)), "%s intro" % id)
		for m in l.markers_of("npc") + l.markers_of("key_item") + l.markers_of("memory"):
			var d := str(m.get("dialogue", ""))
			assert_true(d == "" or Db.dialogue().has(d), "%s %s" % [id, d])
			assert_true(str(m.type) == "memory" or str(m.get("look", "")) == "" or not Db.look(str(m.look)).is_empty(), "%s look" % id)
			for q in (m.get("offers", []) as Array):
				assert_false(QuestBook.def(q).is_empty(), "quest %s" % q)
				assert_true(Db.dialogue().has(d + "_claimed"), "%s thanks the hero" % d)
		for m in l.markers_of("enemy"):
			assert_false(Db.enemy(str(m.kind)).is_empty(), "%s enemy %s" % [id, m.kind])
		for m in l.markers_of("folklore"):
			assert_true(Db.folklore().has(str(m.page)), "%s page %s" % [id, m.page])


func test_promised_pieces() -> void:
	assert_eq(_layout("5-1").markers_of("sluice").size(), 3)
	assert_eq(_layout("5-2").markers_of("echo_bell").size(), 4)
	assert_eq(_layout("5-3").markers_of("mirror").size(), 8)
	assert_eq(_layout("5-4").markers_of("ferry").size(), 3)
	assert_eq(_layout("5-4").markers_of("tool").size(), 2)
	assert_eq(str(_layout("5-4").marker("locket").item), "shrine_locket")
	assert_eq(str(_layout("5-D").marker("entry_gate").requires_item), "shrine_locket")
	assert_true(_layout("5-D").markers_of("enemy").any(func(m): return str(m.kind) == "crypt_keeper"))
	assert_eq(str(_layout("5-B").marker("bell_gift").item), EchoDoor.ITEM)
	assert_eq(_layout("5-B").markers_of("sink_stone").size(), 4)
	for id in OUTDOORS:
		assert_eq(_layout(id).markers_of("echo_door").size(), 1, "%s has a door to come back for" % id)


## Side quests find what they ask for: enough goals in the levels.
func test_quest_pieces_are_placed() -> void:
	var items := {}
	var targets := {}
	for id in WORLD5:
		for m in _layout(id).data.markers:
			if str(m.get("item", "")) != "":
				items[str(m.item)] = int(items.get(str(m.item), 0)) + 1
			if str(m.get("target", "")) != "":
				targets[str(m.target)] = int(targets.get(str(m.target), 0)) + 1
	assert_eq(int(items.get("last_letter", 0)), 1)
	assert_eq(int(items.get("capiz_star", 0)), 1)
	assert_eq(int(targets.get("true_name", 0)), 2)
	assert_eq(int(targets.get("old_ferry", 0)), 1)


## The part of the lady's island that carries the fight never sinks.
func test_a_route_always_stays() -> void:
	var l := _layout("5-B")
	var home: Dictionary = l.marker("multo")
	for m in l.markers_of("sink_stone"):
		for c in m.cells:
			assert_ne(Vector2i(c[0], c[1]), LayoutValidator.cell_of(home))
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI * 0.5
		var c := LayoutValidator.cell_of(home) + Vector2i(roundi(cos(a) * WhiteLady.BELL_RING / l.cell), roundi(sin(a) * WhiteLady.BELL_RING / l.cell))
		assert_true(l.is_walkable(c.x, c.y), "bell %d stands on ground that stays" % i)


func test_locked_until_the_world_before_is_done() -> void:
	var s := SaveGame.new()
	assert_false(Campaign.is_unlocked(s, "5-1"))
	for id in EARLIER:
		s.cleared[id] = true
	assert_true(Campaign.is_unlocked(s, "5-1"))
	assert_false(Campaign.is_unlocked(s, "5-B"))


func test_all_build() -> void:
	_real_save = Game.save
	for id in WORLD5:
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
