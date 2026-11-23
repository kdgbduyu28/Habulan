extends GutTest


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 12345
	return r


func _run(stage := "1-1", hero := "nene") -> RunState:
	return RunState.new(stage, hero)


func test_clear_pays_coins_xp() -> void:
	var save := SaveGame.new()
	var run := _run()
	run.coins = 40
	run.kills = {"bat": 5}
	var res := StageResult.settle(save, run, "clear", _rng())
	assert_eq(save.coins, 40 + 50)
	assert_eq(res.xp, 80 + 5 * int(Db.enemy("bat").xp))
	assert_true(save.progress.cleared.has("1-1"))
	assert_true(save.bestiary.has("bat"))


func test_unknown_enemy_in_kills_is_zero_xp() -> void:
	var save := SaveGame.new()
	var run := _run()
	run.kills = {"not_an_enemy": 1}
	var res := StageResult.settle(save, run, "clear", _rng())
	assert_eq(res.xp, 80)


func test_quit_pays_nothing_but_records_attempt() -> void:
	var save := SaveGame.new()
	var run := _run()
	run.coins = 30
	run.kills = {"bat": 2}
	var res := StageResult.settle(save, run, "quit", _rng())
	assert_eq(save.coins, 0)
	assert_eq(res.coins, 0)
	assert_eq(save.stage_stats["1-1"].attempts, 1)
	assert_eq(save.stage_stats["1-1"].clears, 0)
	assert_false(save.progress.cleared.has("1-1"))
	assert_true(save.bestiary.has("bat"))


func test_stars_rules() -> void:
	var save := SaveGame.new()
	var run := _run()
	run.deaths = 1
	run.villagers_freed = 2
	var res := StageResult.settle(save, run, "clear", _rng())
	assert_eq(res.stars, [true, false, true])
	assert_eq(res.new_stars, 2)


func test_first_three_star_crystal_once() -> void:
	var save := SaveGame.new()
	var run := _run()
	run.villagers_freed = 2
	var res := StageResult.settle(save, run, "clear", _rng())
	assert_eq(res.stars, [true, true, true])
	assert_eq(res.crystals, 1)
	assert_eq(save.crystals, 1)
	var run2 := _run()
	run2.villagers_freed = 2
	var res2 := StageResult.settle(save, run2, "clear", _rng())
	assert_eq(res2.crystals, 0)
	assert_eq(save.crystals, 1)


func test_first_clear_flag() -> void:
	var save := SaveGame.new()
	assert_true(StageResult.settle(save, _run(), "clear", _rng()).first_clear)
	assert_false(StageResult.settle(save, _run(), "clear", _rng()).first_clear)
	assert_eq(save.stage_stats["1-1"].clears, 2)
	assert_eq(save.stage_stats["1-1"].attempts, 2)
	assert_eq(save.stage_stats["1-1"].heroes["nene"], 2)


func test_boss_stage_first_clear_crystals_and_zero_villager_star() -> void:
	var save := SaveGame.new()
	var res := StageResult.settle(save, _run("1-B"), "clear", _rng())
	assert_eq(res.stars, [true, true, true])
	assert_eq(res.crystals, 5 + 1)


func test_xp_levels_hero() -> void:
	var save := SaveGame.new()
	var run := _run()
	var res := StageResult.settle(save, run, "clear", _rng())
	# 80 xp < 100 needed for level 2
	assert_eq(res.levels_gained, 0)
	assert_eq(save.roster.hero("nene").xp, 80)
	var res2 := StageResult.settle(save, _run(), "clear", _rng())
	assert_eq(res2.levels_gained, 1)
	assert_eq(save.roster.hero("nene").level, 2)


func test_full_stash_chest_becomes_coins() -> void:
	var save := SaveGame.new()
	for i in Stash.CAPACITY:
		var it := Item.new()
		it.uid = "filler_%d" % i
		it.base_id = "x"
		assert_true(save.stash.add(it))
	var res := StageResult.settle(save, _run("1-B"), "clear", _rng())
	assert_eq(save.stash.size(), Stash.CAPACITY)
	assert_true(res.items.is_empty())
	assert_gt(save.coins, 150)
