extends GutTest
## The six nights: all six bosses on one set of hearts, after the ending.

var _real: SaveGame


func before_each() -> void:
	_real = Game.save
	Game.save = SaveGame.new()
	Game.save.cleared["6-B"] = true


func after_each() -> void:
	Game.nights = null
	Game.save = _real
	get_tree().paused = false


func _night() -> Level:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(Game.nights.level_id(), Game.nights.hero_id)
	return level


func _boss(level: Level) -> Enemy:
	for n in level.get_tree().get_nodes_in_group("enemies"):
		if n is Enemy and level.is_ancestor_of(n) and LayoutValidator.is_boss((n as Enemy).kind):
			return n
	return null


func test_only_after_the_ending() -> void:
	assert_true(SixNights.is_known(Game.save))
	assert_false(SixNights.is_known(SaveGame.new()))
	var map := WorldMap.new()
	add_child_autofree(map)
	map.setup(SaveGame.new())
	assert_null(map.find_child("Nights", true, false))
	assert_null(map.open_nights())


func test_the_panel_starts_a_run() -> void:
	var map := WorldMap.new()
	add_child_autofree(map)
	map.setup(Game.save)
	assert_not_null(map.find_child("Nights", true, false))
	watch_signals(map)
	var p := map.open_nights()
	autofree(p)
	assert_signal_emitted(map, "nights_requested")
	assert_eq((p.times["nene"] as Label).text, "No win yet")
	p.start_button.pressed.emit()
	assert_not_null(Game.nights)
	assert_eq(Game.level_id, "1-B")


func test_hearts_and_clock_go_on_to_the_next_night() -> void:
	Game.play_nights("nene")
	var level := _night()
	await wait_physics_frames(2)
	assert_not_null(level.night)
	level.hero.vitals.quarters = 5
	level.elapsed = 40.0
	var kills := level.result
	level._on_enemy_died(_boss(level))
	assert_eq(Game.nights.night, 1)
	assert_eq(Game.nights.quarters, 5)
	assert_almost_eq(Game.nights.time, 40.0, 0.2)
	assert_eq(int(kills.kills.get("aswang", 0)), 1, "the kill is kept")
	assert_true(level.boss_rewards_held(), "no way out but on")
	assert_eq(level.hero.input, null)
	level.night._next()
	assert_eq(Game.level_id, "2-B")
	level.free()
	var second := _night()
	assert_eq(second.hero.vitals.quarters, 5, "the hearts that were left")


func test_all_six_pay_once_and_keep_the_best_time() -> void:
	Game.play_nights("totoy")
	Game.nights.night = 5
	Game.nights.time = 300.0
	var gold := Game.save.wallet.amount("gold")
	var level := _night()
	level.elapsed = 50.0
	level.night.boss_down()
	level.night._finish()
	assert_null(Game.nights, "the run is over")
	assert_almost_eq(SixNights.best(Game.save, "totoy"), 350.0, 0.5)
	assert_true(Charms.owned(Game.save, SixNights.PRIZE))
	assert_eq(Game.save.wallet.amount("gold") - gold, SixNights.GOLD_FIRST)
	assert_not_null(level.night.panel)
	var slow := SixNights.make("totoy")
	slow.night = 6
	slow.time = 400.0
	var out := slow.settle(Game.save)
	assert_false(out.new_best)
	assert_eq(out.gold, 0)
	assert_almost_eq(SixNights.best(Game.save, "totoy"), 350.0, 0.5)
	assert_eq(SixNights.best(Game.save, "nene"), -1.0, "each hero has their own")
	var back := SaveGame.from_dict(Game.save.to_dict())
	assert_almost_eq(SixNights.best(back, "totoy"), 350.0, 0.5, "and it is saved")


func test_a_fall_ends_the_run() -> void:
	Game.play_nights("teks")
	Game.nights.night = 2
	var level := _night()
	await wait_physics_frames(2)
	level.hero.vitals.quarters = 0
	level._begin_death()
	level._tick_death(Level.FADE_TIME + Level.TIP_TIME + 0.1)
	assert_null(Game.nights)
	assert_not_null(level.night.panel)
	assert_true(level.hero.vitals.is_dead(), "no second try")
	assert_eq(SixNights.best(Game.save, "teks"), -1.0)
	assert_false(Charms.owned(Game.save, SixNights.PRIZE))


func test_no_way_to_heal_or_resume_out_of_it() -> void:
	Game.play_nights("teks")
	var level := _night()
	level._write_resume()
	assert_true(Game.save.resume.is_empty())
	level.pause()
	var texts := level._pause_menu.find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
	assert_false(texts.has("Restart from checkpoint"))
	assert_true(texts.has("Give up the run"))
	level.resume()
	level._quit_to_lobby()
	assert_null(Game.nights, "leaving ends it")


func test_dawn_trials_do_not_touch_it() -> void:
	Game.save.upgrades["dawn_seal"] = true
	Game.save.flags[DawnTrials.FLAG] = true
	Game.save.cleared["1-B"] = true
	Game.play_nights("teks")
	var b := _boss(_night())
	assert_false(b.has_meta("dawn"))


func test_the_prize_is_not_for_sale() -> void:
	Game.save.wallet.add("gold", 9999)
	for w in range(1, 7):
		for i in ["1", "2", "3", "4", "D", "B"]:
			Game.save.cleared["%d-%s" % [w, i]] = true
	assert_false(Charms.can_buy(Game.save, SixNights.PRIZE))
	var t := TaoPanel.new()
	add_child_autofree(t)
	t.setup(Game.save)
	assert_false(t.listed_charms().any(func(c: Dictionary) -> bool: return str(c.id) == SixNights.PRIZE))


func test_the_long_nights_open_after_a_win() -> void:
	var p := NightsPanel.new()
	add_child_autofree(p)
	p.setup(Game.save)
	assert_eq(p.tabs.size(), 0, "nobody has won yet")
	p.pick(true)
	assert_false(p.long)
	Charms.give(Game.save, SixNights.PRIZE)
	p.pick(true)
	assert_true(p.long)
	assert_eq(p.tabs.size(), 2)
	p.start_button.pressed.emit()
	assert_true(Game.nights.long)


func test_long_nights_are_harder_and_the_shrines_stay_dark() -> void:
	Game.play_nights("totoy")
	var easy := _night()
	var hp := _boss(easy).max_hp
	var mult := easy.hero.vitals.taken_mult
	easy.free()
	Game.play_nights("totoy", true)
	var level := _night()
	await wait_physics_frames(2)
	var b := _boss(level)
	assert_eq(b.max_hp, roundi(hp * SixNights.LONG_HP))
	assert_eq(b.hp, b.max_hp)
	assert_almost_eq(level.hero.vitals.taken_mult, mult * SixNights.LONG_HURT, 0.001)
	level.hero.vitals.quarters = 5
	for cp in level.find_children("*", "Area3D", true, false):
		if cp is Checkpoint:
			level._on_checkpoint(level.hero, cp)
	assert_eq(level.hero.vitals.quarters, 5)


func test_long_nights_keep_their_own_times() -> void:
	var run := SixNights.make("nene", true)
	run.night = 6
	run.time = 500.0
	assert_eq(run.settle(Game.save).gold, SixNights.LONG_GOLD_FIRST)
	assert_almost_eq(SixNights.best(Game.save, "nene", true), 500.0, 0.1)
	assert_eq(SixNights.best(Game.save, "nene"), -1.0)
	var p := NightsPanel.new()
	add_child_autofree(p)
	p.setup(Game.save)
	assert_not_null(p.find_child("Star", true, false))
