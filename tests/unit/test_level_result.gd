extends GutTest
## LevelResult.apply: clear XP, quitting keeps finds, extras pay once, dev rooms, heart pieces.


func _run(level_id: String, outcome: String, hero := "totoy") -> LevelResult:
	var r := LevelResult.make(level_id, hero)
	r.outcome = outcome
	r.time = 120.0
	return r


func test_first_clear_xp_and_cleared() -> void:
	var s := SaveGame.new()
	var r := _run("1-1", "clear")
	r.add_kill("forest_imp", 1)
	r.add_kill("forest_imp", 1)
	var sum := r.apply(s)
	assert_true(s.cleared.has("1-1"))
	assert_true(bool(sum.first_clear))
	assert_eq(int(sum.xp), 42, "40 first clear + 2 imps")
	assert_eq(s.profile.xp, 42)
	assert_eq(int(s.bestiary.forest_imp), 2, "kills reach the bestiary")
	assert_eq(int(s.level_stats["1-1"].attempts), 1)
	assert_eq(int(s.level_stats["1-1"].clears), 1)
	assert_almost_eq(float(s.level_stats["1-1"].best_time), 120.0, 0.001)


func test_replay_clear_xp_10() -> void:
	var s := SaveGame.new()
	_run("1-1", "clear").apply(s)
	var sum := _run("1-1", "clear").apply(s)
	assert_false(bool(sum.first_clear))
	assert_eq(int(sum.xp), 10)
	assert_eq(s.profile.xp, 50)
	assert_eq(int(s.level_stats["1-1"].clears), 2)


func test_quit_keeps_finds_not_clear() -> void:
	var s := SaveGame.new()
	s.quests["r_wood"] = {"accepted": true, "progress": 0, "done": false, "claimed": false}
	var r := _run("1-2", "quit", "nene")
	r.add_find("gold", 34)
	r.add_find("wood", 3)
	r.add_find("spirit_dust", 1)
	r.add_extra("extra_nene", {"gold": 10})
	r.add_secret("hunters_cache")
	r.add_kill("shadow_bat", 1)
	var sum := r.apply(s)
	assert_false(s.cleared.has("1-2"), "quitting never clears the level")
	assert_false(bool(sum.first_clear))
	assert_eq(s.wallet.gold, 44, "gold found + the extra's reward")
	assert_eq(s.wallet.amount("wood"), 3)
	assert_eq(s.wallet.amount("spirit_dust"), 1)
	assert_true(s.extras.has("1-2:extra_nene"), "the extra is kept")
	assert_true(s.secrets.has("1-2:hunters_cache"), "the secret is kept")
	assert_eq(int(sum.xp), 25 + 15 + 1, "extra + secret + kill, no clear XP")
	assert_eq(int(s.level_stats["1-2"].attempts), 1)
	assert_eq(int(s.level_stats["1-2"].clears), 0)
	assert_false(s.level_stats["1-2"].has("best_time"), "no best time without a clear")
	assert_true(s.quests.has("r_wood"), "quest state is left in place")


func test_extra_counted_once() -> void:
	var s := SaveGame.new()
	var a := _run("1-1", "quit")
	a.add_extra("extra_totoy", {"gold": 20, "heart_piece": true})
	assert_false(a.add_extra("extra_totoy"), "one run records it once")
	assert_eq(int(a.apply(s).xp), 25)
	assert_eq(s.wallet.gold, 20)
	assert_eq(s.profile.heart_pieces, 1)
	var b := _run("1-1", "quit")
	b.add_extra("extra_totoy", {"gold": 20, "heart_piece": true})
	assert_eq(int(b.apply(s).xp), 0, "found before: no XP")
	assert_eq(s.wallet.gold, 20, "and no reward a second time")
	assert_eq(s.profile.heart_pieces, 1)


func test_dev_room_never_cleared() -> void:
	var s := SaveGame.new()
	for id in Db.DEV_LEVELS:
		var r := _run(id, "clear")
		r.add_find("gold", 5)
		var sum := r.apply(s)
		assert_false(s.cleared.has(id), "%s is never World 1 progress" % id)
		assert_false(bool(sum.first_clear))
		assert_eq(int(s.level_stats[id].clears), 1, "%s still records stats" % id)
	assert_eq(s.wallet.gold, 15, "finds still count")
	assert_true(s.cleared.is_empty())


func test_heart_pieces_to_container() -> void:
	var s := SaveGame.new()
	s.profile.heart_pieces = 3
	var r := _run("1-4", "quit")
	r.add_contents({"heart_piece": true, "gold": 0, "wood": 2})
	r.add_find("heart_container")
	r.apply(s)
	assert_eq(s.profile.heart_pieces, 0)
	assert_eq(s.profile.max_quarters, 20, "12 + the 4th piece's container + a container")
	assert_eq(s.wallet.amount("wood"), 2)


func test_round_trip_and_drops() -> void:
	var r := _run("dev-room", "in_progress", "teks")
	r.add_find("gold", 9)
	r.add_extra("x", {"wood": 1})
	r.add_kill("forest_imp", 1)
	r.mark_taken("chest_a")
	var back := LevelResult.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_eq(back.hero_id, "teks")
	assert_eq(back.gold, 9)
	assert_eq(Array(back.extras), ["x"])
	assert_eq(int(back.kills.forest_imp), 1)
	assert_true(back.taken.has("chest_a"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 20:
		var d := LevelResult.roll_drops(Db.enemy("root_husk_elite"), rng)
		assert_between(int(d.gold), 15, 20)
		assert_eq(int(d.metal_scraps), 1, "chance 1.0 always drops")
	var nest := LevelResult.roll_drops(Db.enemy("spirit_nest"), rng)
	assert_eq(int(nest.gold), 25)
	assert_eq(int(nest.spirit_dust), 3)
	assert_eq(int(nest.heart_piece), 1)


func test_heart_container_once() -> void:
	var s := SaveGame.new()
	var r := _run("1-B", "clear")
	r.add_find("heart_container")
	r.add_opened("boss_heart")
	assert_false(Campaign.is_taken(s, "1-B", "boss_heart"))
	r.apply(s)
	assert_eq(s.profile.max_quarters, 16)
	assert_true(s.opened.has("1-B/boss_heart"))
	assert_true(Campaign.is_taken(s, "1-B", "boss_heart"), "the replay builds without it")
	assert_false(Campaign.is_taken(s, "1-A", "boss_heart"), "keys are per level")
	var q := _run("dev-puzzles", "quit")
	q.add_opened("chest")
	q.apply(s)
	assert_true(Campaign.is_taken(s, "dev-puzzles", "chest"), "dev rooms record opened chests too")
	var back := LevelResult.from_dict(r.to_dict())
	assert_eq(Array(back.opened), ["boss_heart"])


func test_summary_carries_the_level_end_screen_numbers() -> void:
	var s := SaveGame.new()
	s.profile.xp = 50
	var r := _run("1-1", "clear")
	r.time = 61.5
	r.add_find("gold", 5)
	r.add_extra("extra_totoy", {"gold": 20, "wood": 2})
	r.add_secret("sec_folklore_1")
	var sum := r.apply(s)
	assert_eq(sum.before, {"level": 1, "xp": 50}, "the profile before")
	assert_eq(sum.after, {"level": s.profile.level, "xp": s.profile.xp}, "and after")
	assert_gt(int(sum.after.level), 1, "a level was gained")
	assert_eq(int(sum.gold), 25, "a new extra's reward is counted")
	assert_eq(int(sum.mats.wood), 2)
	assert_eq(sum.extras, ["extra_totoy"])
	assert_eq(sum.secrets, ["sec_folklore_1"])
	assert_eq(float(sum.time), 61.5)


func test_totals_count_extras_and_secrets() -> void:
	var t := LevelResult.totals(LevelLayout.parse(Db.level("1-1")))
	assert_eq(int(t.secrets), 1, "1-1 hides one secret")
	assert_eq(int(t.extras), LevelLayout.parse(Db.level("1-1")).markers_of("extra").size())


func test_clearing_1_4_grants_shrine_key() -> void:
	var s := SaveGame.new()
	_run("1-4", "quit").apply(s)
	assert_false(s.upgrades.has("shrine_key"), "a quit doesn't grant it")
	_run("1-3", "clear").apply(s)
	assert_false(s.upgrades.has("shrine_key"), "only 1-4's clear")
	_run("1-4", "clear").apply(s)
	assert_true(s.upgrades.has("shrine_key"), "clearing 1-4 always leaves the shrine key owned")
	_run("1-4", "clear").apply(s)
	assert_true(s.upgrades.has("shrine_key"), "a replay keeps it")


# --- Polish Task 3: spilled loot is banked when a run ends ---------------------------------------


func test_uncollected_spill_banked_on_quit() -> void:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "totoy")
	await wait_physics_frames(2)
	var far := level.hero.global_position + Vector3(40, 0, 0)  # out of the pickup magnet's reach
	level._spill({"gold": 7, "wood": 2}, far)
	var spilled: Array = []
	for obj in level.world.get_node("Objects").get_children():
		if obj is Pickup and (obj as Pickup).marker_id == "":
			spilled.append(obj)
	assert_eq(spilled.size(), 2, "the chest's loot lies on the floor")
	var gold_before := level.result.gold
	var r := level.take_result("quit")
	assert_not_null(r)
	assert_eq(r.outcome, "quit")
	assert_eq(r.gold, gold_before + 7, "the gold left lying is banked")
	assert_eq(int(r.mats.get("wood", 0)), 2, "and the materials")
	for p in spilled:
		assert_true((p as Pickup).is_taken(), "collected into the result")
	assert_null(level.result, "taken once")
	assert_null(level.take_result("quit"), "a double press takes nothing")
