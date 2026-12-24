extends GutTest
## Campaign: World 1 unlock chain, the boss after the dungeon, "Coming soon" cards, extras
## slots from a layout, and the dev rooms.

const WORLD1: Array = ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B"]


func test_world_data() -> void:
	assert_eq(Db.worlds().size(), 6)
	var names: Array = []
	for n in range(1, 7):
		names.append(str(Db.world(n).name))
		var built := Campaign.levels(n).all(func(d): return Campaign.is_playable(str(d.id)))
		assert_eq(bool(Db.world(n).open), built, "world %d is open once all its levels exist" % n)
		assert_eq(Campaign.levels(n).size(), 6)
		assert_ne(str(Db.world(n).get("boss", "")), "", "world %d boss" % n)
	assert_eq(names, ["The Haunted Forest", "Duwende Village", "Tikbalang Mountains",
			"Kapre's Territory", "The Forgotten Village", "Realm of Darkness"])
	var ids: Array = Campaign.levels(1).map(func(d): return str(d.id))
	assert_eq(ids, WORLD1)
	var rec: Array = Campaign.levels(1).map(func(d): return int(d.recommended))
	assert_eq(rec, [1, 1, 2, 2, 3, 4])
	assert_eq(str(Campaign.levels(1)[4].kind), "dungeon")
	assert_eq(str(Campaign.levels(1)[5].kind), "boss")
	assert_eq(str(Campaign.card(SaveGame.new(), "1-3").name), "Lantern Clearing")


func test_unlock_chain() -> void:
	var s := SaveGame.new()
	assert_true(Campaign.is_unlocked(s, "1-1"), "1-1 is always open")
	for id in WORLD1.slice(1):
		assert_false(Campaign.is_unlocked(s, id), "%s locked on a new save" % id)
	s.cleared["1-1"] = true
	assert_true(Campaign.is_unlocked(s, "1-2"))
	assert_false(Campaign.is_unlocked(s, "1-3"))
	s.cleared["1-2"] = true
	s.cleared["1-3"] = true
	assert_true(Campaign.is_unlocked(s, "1-4"))
	assert_false(Campaign.is_unlocked(s, "1-D"))
	assert_false(Campaign.is_unlocked(s, "2-1"), "World 2 waits for the Aswang")
	assert_eq(Campaign.levels(2).map(func(d): return str(d.id)), ["2-1", "2-2", "2-3", "2-4", "2-D", "2-B"])
	for n in range(3, 7):
		assert_false(Campaign.is_unlocked(s, "%d-1" % n), "World %d waits for the boss before it" % n)


func test_boss_after_dungeon() -> void:
	var s := SaveGame.new()
	for id in ["1-1", "1-2", "1-3", "1-4"]:
		s.cleared[id] = true
	assert_true(Campaign.is_unlocked(s, "1-D"))
	assert_false(Campaign.is_unlocked(s, "1-B"), "1-B needs the dungeon")
	s.cleared["1-D"] = true
	assert_true(Campaign.is_unlocked(s, "1-B"))


func test_missing_layout_not_playable() -> void:
	var s := SaveGame.new()
	for id in WORLD1:
		assert_eq(Campaign.is_playable(id), Db.level_exists(id), id)
	assert_false(Campaign.is_playable("9-9"), "no layout file: not playable")
	assert_eq(Campaign.extras_slots("9-9"), {}, "no layout: no extras slots")
	# World 1 now has its layouts (Plan 4): 1-1 is open and playable on a new save.
	var c := Campaign.card(s, "1-1")
	assert_true(bool(c.playable))
	assert_true(bool(c.unlocked))
	assert_false(bool(c.cleared))
	assert_eq(int(c.recommended), 1)
	assert_eq(Campaign.next_level(s), "1-1")


func test_extras_slots_from_dev_puzzles() -> void:
	var slots := Campaign.extras_slots("dev-puzzles")
	assert_eq((slots.totoy as Array).size(), 1)
	assert_eq((slots.nene as Array).size(), 2)
	assert_eq((slots.teks as Array).size(), 1)
	assert_false(bool(slots.nene[0].found))
	var s := SaveGame.new()
	s.extras[LevelResult.marker_key("dev-puzzles", "extra_teks")] = true
	var found := Campaign.extras_slots("dev-puzzles", s)
	assert_true(bool(found.teks[0].found))
	assert_false(bool(found.totoy[0].found))
	assert_eq(str(found.teks[0].id), "extra_teks")


func test_dev_rooms_never_lock() -> void:
	var s := SaveGame.new()
	assert_eq(Campaign.dev_rooms(), ["dev-room", "dev-puzzles", "dev-enemies"])
	for id in Campaign.dev_rooms():
		assert_true(Campaign.is_unlocked(s, id), id)
		assert_true(Campaign.is_playable(id), id)
		var r := LevelResult.make(id, "totoy")
		r.outcome = "clear"
		r.apply(s)
		var c := Campaign.card(s, id)
		assert_false(bool(c.cleared), "%s never shows as World 1 progress" % id)
		assert_eq(str(c.kind), "dev")
		assert_ne(str(c.name), "")
	assert_false(Campaign.is_unlocked(s, "1-2"), "dev clears unlock nothing")
