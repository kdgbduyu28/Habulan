extends GutTest
## The practice yard: nothing there counts but the moves tried.

var _real: SaveGame


func before_each() -> void:
	_real = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	Game.save = _real
	get_tree().paused = false


func _yard(hero := "totoy") -> Level:
	Game.play_yard(hero)
	assert_eq(Game.level_id, PracticeYard.LEVEL)
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(Game.level_id, hero)
	return level


func test_the_layout_is_sound() -> void:
	assert_eq(LayoutValidator.validate(LevelLayout.parse(PracticeYard.data())), PackedStringArray())


func test_every_move_has_its_own_id() -> void:
	for h: String in Db.HERO_IDS:
		var ids := {}
		for m: Dictionary in MovesPanel.moves(h):
			ids[str(m.id)] = true
		assert_eq(ids.size(), MovesPanel.moves(h).size(), h)
		assert_false(ids.has("all"))


func test_a_dummy_takes_any_blow_and_stays() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	var d := level.yard.dummies[0]
	var at := d.global_position
	var info := HitInfo.new()
	info.damage = 500
	info.stagger = 100
	info.knock = Vector3(9, 0, 0)
	for i in 3:
		d.take_hit(info)
	assert_eq(level.yard.blows, 3)
	assert_eq(level.yard.harm, 1500)
	assert_eq(d.state(), "stagger")
	await wait_physics_frames(50)
	assert_true(d.is_alive())
	assert_eq(d.hp, d.max_hp)
	assert_eq(d.state(), "idle")
	assert_lt(d.global_position.distance_to(at), 0.2)


func test_doing_a_move_ticks_it_off_and_all_of_them_pay_once() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	var save := Game.save
	var gold := save.wallet.gold
	assert_eq(level.yard.move.id, "chain")
	level.hero.kit.heavy()
	assert_true(PracticeYard.has_done(save, "totoy", "heavy"))
	assert_eq(level.yard.move.id, "heavy", "the tick shows for a moment")
	await wait_seconds(PracticeYard.TICK_TIME + 0.3)
	assert_eq(level.yard.move.id, "chain")
	for m: Dictionary in MovesPanel.moves("totoy"):
		level.hero.kit.did(str(m.id))
	assert_eq(PracticeYard.done_count(save, "totoy"), 9)
	assert_eq(save.wallet.gold, gold + PracticeYard.PRIZE)
	level.hero.kit.did("heavy")
	assert_eq(save.wallet.gold, gold + PracticeYard.PRIZE)
	await wait_seconds(PracticeYard.TICK_TIME + 0.3)
	assert_true(level.yard.move.is_empty())
	assert_eq(PracticeYard.done_count(save, "nene"), 0)


func test_each_hero_can_do_the_moves_the_kits_report() -> void:
	# The strings in the kits and the ids in data/moves.json must be the same ones.
	for h: String in Db.HERO_IDS:
		var src := FileAccess.get_file_as_string("res://scripts/level/kits/%s_kit.gd" % h)
		for m: Dictionary in MovesPanel.moves(h):
			var id := str(m.id)
			assert_true(src.contains('did("%s"' % id) or src.contains('else "%s")' % id) \
					or (h == "nene" and NeneKit.AMMO_COLORS.has(id)) or (h == "teks" and TeksKit.SPELL_COST_DEFAULTS.has(id)), h + " " + id)


func test_the_sparring_dummy_swings_and_a_block_counts() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	var hero := level.hero
	var d := level.yard.dummies[1]
	hero.global_position = d.global_position + Vector3(0, 0, 1.3)
	hero.facing = 0.0
	hero.last_safe = hero.global_position
	var q := hero.vitals.quarters
	await wait_physics_frames(110)
	assert_eq(hero.vitals.quarters, q - 1, "a quarter of a heart")
	var info := HitInfo.new()
	info.from_pos = hero.global_position + Vector3(0, 0, -1)
	hero.kit.guard(true)
	hero.kit.on_hit(info)
	assert_true(PracticeYard.has_done(Game.save, "totoy", "block"))


func test_nothing_done_there_counts() -> void:
	Game.save.resume = {"level_id": "1-2", "hero_id": "nene", "checkpoint_id": "", "quarters": 5, "result": {}}
	var before := Game.save.resume.duplicate(true)
	var level := _yard()
	await wait_physics_frames(3)
	assert_null(level.result)
	level.yard.call_foes("forest_imp", 1)
	await wait_physics_frames(3)
	level.yard.foes[0].die()
	await wait_physics_frames(50)
	assert_eq(int(Game.save.bestiary.get("forest_imp", 0)), 0)
	assert_eq(level.world.get_node("Objects").find_children("drop_*", "", false, false).size(), 0)
	assert_false(level.use_quick(0))
	level._write_resume()
	level._quit_to_lobby()
	assert_eq(Game.last_scene_request, Game.LOBBY)
	assert_eq(Game.save.resume, before, "the run waiting in camp is still there")
	assert_eq(Game.save.profile.xp, 0)
	assert_true(Game.save.cleared.is_empty())


func test_a_hero_who_falls_stands_up_in_an_empty_yard() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	level.yard.call_foes("forest_imp", 3)
	level.hero.vitals.quarters = 2
	level._respawn_hero()
	await wait_physics_frames(2)
	assert_false(level.yard.someone_there())
	assert_eq(level.hero.vitals.quarters, level.hero.vitals.max_quarters)
	level.hero.vitals.quarters = 3
	level.yard._unhurt = PracticeYard.HEAL_AFTER
	await wait_physics_frames(2)
	assert_eq(level.hero.vitals.quarters, level.hero.vitals.max_quarters, "hearts come back by themselves")


func test_the_board_and_the_pause_menu_call_enemies() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	var board := level.world.get_node("Objects").find_children("*", "Npc", true, false)[0] as YardSign
	board.interact(level.hero)
	assert_true(get_tree().paused)
	assert_null(level.yard.open_foes(), "only one at a time")
	level.yard.close_foes()
	assert_false(get_tree().paused)
	level.pause()
	var menu := level._pause_menu
	await wait_frames(2)
	var words := []
	for b: Button in menu.find_children("*", "Button", true, false):
		words.append(b.text)
	assert_true(words.has("Call an enemy") and words.has("Back to camp"), str(words))
	assert_false(words.has("Restart level"))
	menu.foes_pressed.emit()
	var p: FoesPanel = level.yard._foes_layer.find_children("*", "FoesPanel", true, false)[0]
	(p.buttons["forest_imp"][1] as Button).pressed.emit()
	assert_false(get_tree().paused)
	assert_eq(level.yard.foes.size(), 3)


func test_the_way_there_from_camp() -> void:
	Game.save.seen["intro"] = true
	Game.save.seen["skills_hint"] = true
	Game.save.seen[PracticeYard.key("nene", "kick")] = true
	var lobby: Lobby3D = (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate()
	add_child_autofree(lobby)
	await wait_physics_frames(3)
	var skills := lobby.open_skills()
	skills.show_hero("nene")
	skills.moves_button.pressed.emit()
	var m := lobby.top_content() as MovesPanel
	assert_not_null(m)
	await wait_frames(4)
	assert_true(m.practise_button.has_focus())
	m.practise_button.pressed.emit()
	assert_eq(Game.level_id, PracticeYard.LEVEL)
	assert_eq(Game.selected_hero, "nene")
	assert_eq(Game.last_scene_request, Game.LEVEL)


func test_a_shock_ring_never_catches_a_rolling_hero() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	var hero := level.hero
	var q := hero.vitals.quarters
	for rolling: bool in [true, false]:
		hero._enter(Hero.State.DODGE if rolling else Hero.State.IDLE)
		hero._iframes = 0.0  # the roll's last part
		var ring := ShockRing.new()
		level.world.add_child(ring)
		ring.global_position = hero.global_position + Vector3(ring._r, 0, 0)
		ring._physics_process(1.0 / 60.0)
		assert_eq(hero.vitals.quarters < q, not rolling, "rolling: %s" % rolling)
		ring.free()


func test_a_ring_whose_sender_is_gone_still_hits() -> void:
	var level := _yard()
	await wait_physics_frames(3)
	var hero := level.hero
	var q := hero.vitals.quarters
	var sender := Node3D.new()
	var ring := ShockRing.new()
	ring.attacker = sender
	level.world.add_child(ring)
	ring.global_position = hero.global_position + Vector3(ring._r, 0, 0)
	sender.free()
	ring._physics_process(1.0 / 60.0)
	assert_lt(hero.vitals.quarters, q)
	assert_null(hero.hurt_by.attacker)
	ring.free()
	var info := HitInfo.new()
	var other := Node3D.new()
	info.attacker = other
	other.free()
	assert_null(info.duplicate_info().attacker)
