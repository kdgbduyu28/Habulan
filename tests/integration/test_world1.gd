extends GutTest
## Plan 4 Tasks 7-12: the six World 1 layouts. Each `test_<id>_validates` asserts 0 validator
## errors (extras required), the checkpoint count, a hero-only extra per hero, the enemies the
## level must hold and the size limit. Each `test_<id>_builds` loads the level scene on a fresh
## save (intro marked seen, since an intro pauses the tree). The level pass (2026-12-15) adds
## hints, relief (heightmap, h0..h2+ paths, a bridged ravine) and fight variety per level.

## Size limit for the outdoor levels (the level pass grew them past 64x40).
const OUTDOOR := Vector2i(88, 48)
const WORLD1 := ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B"]
const FOREST := ["1-1", "1-2", "1-3", "1-4"]

var level: Level
var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


## Shared checks. `enemies` is {kind: minimum count}.
func _validates(id: String, size: Vector2i, cps: Vector2i, enemies: Dictionary,
		theme := "forest") -> LevelLayout:
	var l := LevelLayout.parse(Db.level(id))
	assert_eq(l.id, id, "%s loads" % id)
	assert_true(l.extras_required, "%s demands extras" % id)
	var errors := LayoutValidator.validate(l)
	assert_eq(errors.size(), 0, "%s validator errors: %s" % [id, ", ".join(errors)])
	var n := l.markers_of("checkpoint").size()
	assert_between(n, cps.x, cps.y, "%s has %d checkpoints" % [id, n])
	for hero in Db.HERO_IDS:
		var found := 0
		for m in l.markers_of("extra"):
			if str((m as Dictionary).get("hero", "")) == hero:
				found += 1
		assert_gt(found, 0, "%s has an extra for %s" % [id, hero])
	var counts: Dictionary = {}
	for m in l.markers_of("enemy"):
		var k := str((m as Dictionary).get("kind", "forest_imp"))
		counts[k] = int(counts.get(k, 0)) + 1
	for k in enemies:
		assert_true(int(counts.get(k, 0)) >= int(enemies[k]),
				"%s has at least %d %s (found %d)" % [id, int(enemies[k]), k, int(counts.get(k, 0))])
	assert_true(l.width <= size.x and l.depth <= size.y,
			"%s is %dx%d, limit %dx%d" % [id, l.width, l.depth, size.x, size.y])
	assert_eq(l.theme, theme, "%s uses the %s theme" % [id, theme])
	assert_false(str(l.data.get("notes", "")).is_empty(), "%s has route notes" % id)
	return l


func _builds(id: String) -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	var intro := str(Db.level(id).get("intro_dialogue", ""))
	if intro != "":
		Game.save.seen[intro] = true
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(id, "totoy")
	await wait_physics_frames(2)
	assert_eq(level.layout.id, id)
	assert_not_null(level.hero, "%s spawns the hero" % id)
	assert_null(level.dialogue_box, "%s: no intro over a save that has seen it" % id)


# --- 1-1 Old Footpath --------------------------------------------------------------------------

func test_1_1_validates() -> void:
	var l := _validates("1-1", OUTDOOR, Vector2i(3, 5), {"forest_imp": 10, "root_husk": 1})
	assert_eq(str(l.data.get("intro_dialogue", "")), "intro_1_1")
	assert_true(Db.dialogue().has("intro_1_1"), "the intro exists")
	var npc := l.marker("ermitanyo")
	assert_eq(str(npc.get("type", "")), "npc", "Ermitanyo is at the starting camp")
	assert_true(Db.dialogue().has(str(npc.get("dialogue", ""))), "Ermitanyo has lines")
	assert_eq(str(l.marker("sec_folklore_1").get("type", "")), "folklore", "the folklore page")
	assert_true(bool(l.marker("sec_folklore_1").get("secret", false)), "the page counts as a secret")
	assert_true(Db.folklore().has(str(l.marker("sec_folklore_1").get("page", ""))), "a real page")
	var crawl := 0
	for r in l.depth:
		for col in l.width:
			if str(l.cell_at(col, r).get("piece", "")) == "crawl":
				crawl += 1
	assert_gt(crawl, 0, "a crawl gap")
	assert_eq(l.markers_of("block").size(), 1, "the push block")
	var enc := l.marker("ambush")
	assert_eq((enc.get("enemies", []) as Array).size(), 5, "4 imps + 1 husk in the clearing")
	assert_eq((enc.get("gates", []) as Array).size(), 2, "the clearing's gates close")


func test_1_1_builds() -> void:
	await _builds("1-1")


# --- 1-2 Broken Bridge -------------------------------------------------------------------------

func test_1_2_validates() -> void:
	var l := _validates("1-2", OUTDOOR, Vector2i(3, 5), {"shadow_bat": 6})
	var bridges := 0
	for m in l.markers_of("gate"):
		if str((m as Dictionary).get("style", "")) == "bridge":
			bridges += 1
	assert_gt(bridges, 0, "bridge-style gates")
	assert_eq((l.marker("sw_far").get("accepts", []) as Array), ["lid", "shot", "spell"])
	var cache := l.marker("sec_hunters_cache")
	assert_eq(str(cache.get("type", "")), "chest", "the hunter's cache is a chest")
	assert_true(bool(cache.get("secret", false)), "and a secret")
	# The first two-step puzzle: the block's plate raises section A, the switch section B.
	var to_plate := 0
	var to_switch := 0
	for link in l.links:
		if str(link[0]) == "plate_a":
			to_plate += 1
		elif str(link[0]) == "sw_far":
			to_switch += 1
	assert_gt(to_plate, 0)
	assert_gt(to_switch, 0)


func test_1_2_builds() -> void:
	await _builds("1-2")


# --- 1-3 Lantern Clearing ----------------------------------------------------------------------

func test_1_3_validates() -> void:
	var l := _validates("1-3", OUTDOOR, Vector2i(3, 5),
			{"root_husk": 3, "lantern_wisp": 2, "root_husk_elite": 1})
	var posts := l.markers_of("spirit_lantern_post")
	assert_eq(posts.size(), 3, "three spirit lantern posts")
	var gate := l.marker("gate_exit")
	assert_eq(str(gate.get("mode", "")), "all", "the exit gate needs all three")
	var linked := 0
	for link in l.links:
		if str(link[1]) == "gate_exit":
			linked += 1
	assert_eq(linked, 3)
	var elite := l.marker("elite_husk")
	assert_true(bool(elite.get("elite", false)), "the elite big husk")
	var falls := l.marker("hid_falls")
	assert_eq(str(falls.get("style", "")), "waterfall")
	assert_eq(str(l.marker("sec_waterfall_shrine").get("type", "")), "secret")
	assert_eq(l.markers_of("trail").size(), 1, "the spirit-light trail toward the exit")


func test_1_3_builds() -> void:
	await _builds("1-3")


# --- 1-4 Abandoned Hamlet ----------------------------------------------------------------------

func test_1_4_validates() -> void:
	var l := _validates("1-4", OUTDOOR, Vector2i(3, 5), {"forest_imp": 1})
	assert_gt(l.markers_of("hut").size(), 2, "huts")
	var quests := {"lola_ines": "s_lost_charm", "mang_tonyo": "s_hunter_trap", "aling_rosa": "s_keepsake"}
	var tao := 0
	for m in l.markers_of("npc"):
		var npc := m as Dictionary
		if bool(npc.get("tao_stall", false)):
			tao += 1
		var who := str(npc.get("npc_id", ""))
		if quests.has(who):
			assert_true((npc.get("offers", []) as Array).has(quests[who]), "%s offers %s" % [who, quests[who]])
			assert_true((npc.get("claims", []) as Array).has(quests[who]), "%s pays %s" % [who, quests[who]])
			assert_true(Db.dialogue().has(str(npc.get("dialogue", ""))), "%s has lines" % who)
			quests.erase(who)
	assert_eq(quests.size(), 0, "all three villagers are here")
	assert_eq(tao, 1, "a Tao stall")
	assert_eq(str(l.markers_of("quest_item")[0].get("item", "")), "lost_charm")
	assert_eq(l.markers_of("trap").size(), 3, "three snares")
	var chest := l.marker("keepsake_chest")
	assert_eq(str(chest.get("item", "")), "keepsake")
	assert_true(bool(chest.get("hidden", false)), "the keepsake chest is hidden")
	assert_eq(l.markers_of("nest").size(), 1, "the spirit nest arena")
	assert_true(l.links.has(["nest", "key_gate"]), "the nest's death opens the way to the key")
	assert_eq(str(l.marker("key").get("item", "")), "shrine_key")
	assert_eq(str(l.marker("sw_short").get("sets_flag", "")), "shortcut_1_4")
	assert_eq(str(l.marker("gate_short").get("flag", "")), "shortcut_1_4", "the flag gate near the start")


func test_1_4_builds() -> void:
	await _builds("1-4")


# --- 1-D Cursed Forest Shrine ------------------------------------------------------------------

func test_1_D_validates() -> void:
	var l := _validates("1-D", Vector2i(48, 48), Vector2i(3, 5), {"forest_imp": 4}, "shrine")
	assert_eq(str(l.marker("entry_gate").get("requires_item", "")), "shrine_key", "the shrine key opens the way in")
	assert_true(bool(l.marker("flame_path").get("trail", false)), "the flame marks are a trail path")
	assert_eq(l.markers_of("trail").size(), 1, "lantern smoke over the marks")
	assert_eq(PuzzleLogic.switch_accepts(l.marker("sw_split")).size(), PuzzleLogic.ALL_SOURCES.size(),
			"the walkway switch takes any hero's hit")
	assert_eq(str(l.marker("root_gate").get("mode", "")), "any")
	assert_eq(str(l.marker("root_lever").get("weight", "")), "heavy")
	assert_true(l.links.has(["root_plate", "root_gate"]), "the block-and-plate alternative")
	assert_eq(float(l.marker("gal_switch").get("hold", 0)), 5.0, "the gallery's timed switch")
	assert_true(l.links.has(["gal_plate", "gal_gate"]) and l.links.has(["gal_switch", "gal_gate"]))
	assert_eq(str(l.marker("gal_bar").get("material", "")), "wood")
	assert_true(l.links.has(["gal_brazier", "gal_fire"]))
	var cp: Vector2i = LayoutValidator.cell_of(l.marker("cp4"))
	var ex: Vector2i = LayoutValidator.cell_of(l.markers_of("exit")[0])
	assert_lt(Vector2(cp - ex).length(), 6.0, "a checkpoint just before the boss door")


func test_1_D_builds() -> void:
	await _builds("1-D")


# --- 1-B Aswang --------------------------------------------------------------------------------

func test_1_B_validates() -> void:
	var l := _validates("1-B", Vector2i(24, 24), Vector2i(1, 1), {"aswang": 1}, "shrine")
	assert_eq(str(l.data.get("intro_dialogue", "")), "pre_boss")
	var boss := l.marker("aswang")
	var centre := Vector2(float(l.width) / 2.0, float(l.depth) / 2.0)
	assert_lt(Vector2(LayoutValidator.cell_of(boss)).distance_to(centre), 4.0, "the Aswang at the centre")
	var posts := l.markers_of("spirit_lantern_post")
	assert_eq(posts.size(), 4, "four lantern posts")
	for m in posts:
		assert_true(bool((m as Dictionary).get("lit", false)), "%s is lit at the start" % str((m as Dictionary).id))
	for id in ["exit", "boss_heart", "lantern_gift"]:
		assert_true(bool(l.marker(id).get("hidden_until_boss", false)), "%s appears only after her death" % id)
	assert_eq(str(l.marker("lantern_gift").get("item", "")), "spirit_lantern")
	var notes := str(l.data.get("notes", ""))
	assert_string_contains(notes, "BALANCE NOTE")
	assert_string_contains(notes, "level 4")


func test_1_B_builds() -> void:
	await _builds("1-B")


# --- level pass: hints, relief, variety -------------------------------------------------------

func test_world1_hints_required() -> void:
	for id in WORLD1:
		var l := LevelLayout.parse(Db.level(id))
		assert_true(l.hints_required, "%s demands a hint by every puzzle" % id)


func test_outdoor_levels_have_relief() -> void:
	for id in FOREST:
		var l := LevelLayout.parse(Db.level(id))
		assert_ne(l.heightmap, "", "%s has a heightmap" % id)
		var has_low := false
		var has_high := false
		var bridged_void := false
		for r in l.depth:
			for c in l.width:
				if not l.is_walkable(c, r):
					continue
				var cell := l.cell_at(c, r)
				var h := int(cell.get("h", 0))
				if str(cell.piece) == "ladder":
					h = int(cell.get("base", 0))
				has_low = has_low or h == 0
				has_high = has_high or h >= 2
				if str(cell.piece) != "bridge":
					continue
				for d in LayoutValidator.NEIGHBOURS:
					var n: Vector2i = Vector2i(c, r) + d
					if n.x >= 0 and n.y >= 0 and n.x < l.width and n.y < l.depth and l.cell_at(n.x, n.y).is_empty():
						bridged_void = true
		assert_true(has_low, "%s has walkable ground at h0" % id)
		assert_true(has_high, "%s has walkable ground at h2 or higher" % id)
		assert_true(bridged_void, "%s has a ravine (void) crossed by a bridge" % id)


func test_variety_per_level() -> void:
	for id in ["1-1", "1-2", "1-3", "1-4", "1-D"]:
		var l := LevelLayout.parse(Db.level(id))
		var gated := false
		var mixed := false
		for e in l.markers_of("encounter"):
			var gates: Variant = (e as Dictionary).get("gates", [])
			if gates is Array and not (gates as Array).is_empty():
				gated = true
			var melee := false
			var ranged := false
			var ids: Variant = (e as Dictionary).get("enemies", [])
			if not ids is Array:
				continue
			for x in (ids as Array):
				var kind := str(l.marker(str(x)).get("kind", ""))
				var roster: Dictionary = Db.enemies().get(kind, {})
				var brain := str(roster.get("brain", ""))
				melee = melee or brain == "melee"
				ranged = ranged or brain == "ranged" or brain == "flier"
			mixed = mixed or (melee and ranged)
		assert_true(gated, "%s has an encounter that locks gates" % id)
		assert_true(mixed, "%s has a mixed group (melee + ranged or flier)" % id)
		var elite_ok := false
		var enemies := l.markers_of("enemy")
		for m in enemies:
			if not bool((m as Dictionary).get("elite", false)):
				continue
			var at := LayoutValidator.cell_of(m)
			var helpers := 0
			for o in enemies:
				if str((o as Dictionary).get("id", "")) == str((m as Dictionary).get("id", "")):
					continue
				var oc := LayoutValidator.cell_of(o)
				if maxi(absi(oc.x - at.x), absi(oc.y - at.y)) <= 4:
					helpers += 1
			elite_ok = elite_ok or helpers >= 2
		assert_true(elite_ok, "%s has an elite with at least 2 helpers within 4 cells" % id)
