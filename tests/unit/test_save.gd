extends GutTest


func test_round_trip() -> void:
	var s := SaveGame.new()
	s.coins = 120; s.crystals = 3; s.active_hero = "teks"
	s.roster.hero("teks").level = 4
	s.roster.hero("teks").ranks["skill"] = 3
	s.progress.cleared["1-1"] = true
	s.progress.stars["1-1"] = [true, false, true]
	var r := SaveGame.from_dict(s.to_dict())
	assert_eq(r.coins, 120); assert_eq(r.crystals, 3); assert_eq(r.active_hero, "teks")
	assert_eq(r.roster.hero("teks").ranks["skill"], 3)
	assert_eq(r.progress.stars["1-1"], [true, false, true])


func test_old_arpg_save_starts_fresh() -> void:
	var r := SaveGame.from_dict({"version": 1, "gold": 999, "active_hero": "barbarian"})
	assert_eq(r.coins, 0); assert_eq(r.active_hero, "nene")


func test_unknown_hero_falls_back() -> void:
	assert_eq(SaveGame.from_dict({"version": 2, "active_hero": "archer"}).active_hero, "nene")


func test_corrupt_file_backed_up() -> void:
	var p := "user://test_corrupt.json"
	var f := FileAccess.open(p, FileAccess.WRITE); f.store_string("{not json"); f.close()
	var s := SaveGame.load_from(p)
	assert_eq(s.coins, 0)
	assert_true(FileAccess.file_exists(p + ".bak"))
	for q in [p, p + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(q))


func test_skill_points() -> void:
	var h := HeroState.new("nene")
	assert_eq(h.skill_points(), 0)
	assert_false(h.rank_up("shoot"))
	h.level = 4
	assert_eq(h.skill_points(), 3)
	assert_true(h.rank_up("shoot")); assert_true(h.rank_up("shoot"))
	assert_eq(h.ranks["shoot"], 3); assert_eq(h.skill_points(), 1)


func test_rank_cap() -> void:
	var h := HeroState.new("nene"); h.level = 20
	for i in 4: h.rank_up("special")
	assert_false(h.rank_up("special"))
	assert_eq(h.ranks["special"], 5)


func test_power_and_special_max() -> void:
	assert_eq(HeroStats.special_max(1), 3); assert_eq(HeroStats.special_max(3), 4); assert_eq(HeroStats.special_max(5), 5)
	assert_almost_eq(HeroStats.ability_mult(3), 1.2, 0.0001)
	var s := StatBlock.new(); s.max_hp = 140; s.power = 12; s.defence = 10
	assert_eq(HeroStats.power_rating(s), 43)


func test_ranks_beyond_level_are_trimmed_on_load() -> void:
	var h := HeroState.from_dict({"hero_id": "teks", "level": 2, "ranks": {"shoot": 5, "skill": 5, "special": 5}})
	assert_eq(h.skill_points(), 0)


func test_hero_stats_from_data() -> void:
	pending("Old 2D hero data shape; Plan 3 rewrites this test with the lobby/economy")
	return
	var s := HeroStats.compute(HeroState.new("totoy"), Stash.new())
	assert_almost_eq(s.max_hp, 140.0, 0.001)
	assert_almost_eq(s.defence, 10.0, 0.001)
