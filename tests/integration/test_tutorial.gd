extends GutTest
## The tutorial phase of a first run of 1-1.

var _real_save: SaveGame
var level: Level = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen["intro_1_1"] = true


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save
	InputMap.load_from_project_settings()
	level = null


func _level(id := "1-1", resume := {}, hero := "totoy") -> Tutorial:
	level = Level.new()
	add_child_autofree(level)
	level.load_level(id, hero, resume)
	return level.tutorial


## The tutorial in a level, stepped by hand: the level itself stands still, so the input
## snapshot is only what the test writes.
func _by_hand() -> Tutorial:
	var t := _level()
	await wait_physics_frames(2)
	level.set_physics_process(false)
	level.hero.set_physics_process(false)
	t.set_physics_process(false)
	_clear_input()
	return t


func _clear_input() -> void:
	level.input.move = Vector2.ZERO
	level.input.cam = Vector2.ZERO
	level.input.cam_delta = Vector2.ZERO
	for a in HeroInput.ACTIONS:
		level.input.pressed[a] = false
		level.input.held[a] = false
		level.input.released[a] = false


func _run(t: Tutorial, seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		if is_instance_valid(t) and not t.is_queued_for_deletion():
			t._physics_process(0.05)


func _press(t: Tutorial, action: String) -> void:
	level.input.pressed[action] = true
	_run(t, 0.05)
	_clear_input()


func _key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	return k


func test_only_a_new_save_in_1_1() -> void:
	assert_not_null(_level(), "a new save")
	assert_null(_level("dev-enemies"), "not in other levels")
	assert_null(_level("1-2"))
	Game.save.settings["control_tips"] = false
	assert_null(_level(), "control tips off")
	Game.save.settings["control_tips"] = true
	Game.save.cleared["1-1"] = true
	assert_null(_level(), "already cleared 1-1")
	Game.save.cleared.clear()
	Game.save.seen["tips_done"] = true
	assert_null(_level(), "already done or skipped")


func test_steps_progress_to_the_end() -> void:
	var t: Tutorial = await _by_hand()
	assert_eq(t.phase, "welcome")
	_run(t, Tutorial.WELCOME_TIME + 0.1)
	assert_eq([t.phase, t.step, t.progress_text()], ["step", "move", "1 / 8"])
	_press(t, "dodge")
	assert_eq(t.step, "move", "only the step on screen counts")
	level.input.move = Vector2(0, -1)
	_run(t, Tutorial.MOVE_TIME + 0.05)
	_clear_input()
	assert_eq([t.phase, t.done_count(), t.progress_text()], ["tick", 1, "1 / 8"], "ticked")
	assert_true((t._pips.get_node("move/Tick") as Control).visible)
	_run(t, Tutorial.TICK_TIME + 0.1)
	assert_eq([t.step, t.progress_text()], ["camera", "2 / 8"])
	level.input.cam_delta = Vector2(0.3, 0)
	_run(t, 0.15)
	_clear_input()
	_run(t, Tutorial.TICK_TIME + 0.1)
	# No enemy is near: each move is practised as it is.
	for a in ["attack_light", "dodge", "guard", "skill", "lock_on"]:
		if a == "guard":
			level.input.held["guard"] = true
			_run(t, 0.25)
			_clear_input()
		else:
			_press(t, a)
		assert_eq(t.phase, "tick", a)
		_run(t, Tutorial.TICK_TIME + 0.1)
	assert_eq([t.step, t.progress_text()], ["interact", "8 / 8"])
	_press(t, "interact")
	assert_eq(t.phase, "step", "nothing in reach yet")
	assert_false(Game.save.seen.has("tips_done"))
	var n := Game.persist_count
	level.hero.interact_target = level.hero
	_press(t, "interact")
	assert_true(Game.save.seen.has("tips_done"), "remembered with the last step")
	assert_gt(Game.persist_count, n, "and written at once")
	assert_false(Game.save.seen.has("tip_move"), "the step marks are gone")
	_run(t, Tutorial.TICK_TIME + 0.1)
	assert_eq(t.phase, "outro")
	_run(t, Tutorial.OUTRO_TIME + 0.1)
	assert_eq(t.phase, "over")
	await wait_physics_frames(2)
	assert_false(is_instance_valid(t))
	assert_eq(level.hud.toast_top, HUD3D.TOAST_TOP)


func test_interact_jumps_the_queue_while_something_is_in_reach() -> void:
	var t: Tutorial = await _by_hand()
	_run(t, Tutorial.WELCOME_TIME + 0.1)
	level.hero.interact_target = level.hero
	_run(t, 0.1)
	assert_eq(t.step, "interact")
	level.hero.interact_target = null
	_run(t, 0.15)
	assert_eq(t.step, "move", "walked away: back to the first one")


func test_skip_by_button() -> void:
	var t := _level()
	await wait_physics_frames(2)
	assert_true(t.visible)
	watch_signals(t)
	var n := Game.persist_count
	t._skip.pressed.emit()
	assert_signal_emitted_with_parameters(t, "finished", [true])
	assert_true(Game.save.seen.has("tips_done"))
	assert_gt(Game.persist_count, n)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(t))
	assert_null(_level(), "it never returns")


func test_skip_by_key_and_pad() -> void:
	var t := _level()
	await wait_physics_frames(2)
	get_viewport().push_input(_key(KEY_W))
	assert_ne(t.phase, "over", "playing doesn't skip it")
	assert_string_contains(t._skip.text, OS.get_keycode_string(Tutorial.skip_key()))
	get_viewport().push_input(_key(Tutorial.skip_key()))
	assert_eq(t.phase, "over")
	assert_true(Game.save.seen.has("tips_done"))
	Game.save.seen.erase("tips_done")
	var u := _level()
	await wait_physics_frames(2)
	var j := InputEventJoypadButton.new()
	j.button_index = Tutorial.skip_pad()
	j.pressed = true
	get_viewport().push_input(j)
	assert_eq(u.phase, "over")


func test_skip_avoids_the_players_bindings() -> void:
	var k := Tutorial.skip_key()
	for a in Bindings.REMAPPABLE:
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				assert_ne((ev as InputEventKey).physical_keycode, k, a)
			elif ev is InputEventJoypadButton:
				assert_ne((ev as InputEventJoypadButton).button_index, Tutorial.skip_pad(), a)
	Bindings.apply_one("jump", {"key": k, "joy": Tutorial.skip_pad()})
	assert_ne(Tutorial.skip_key(), k, "another key once this one is taken")
	assert_ne(Tutorial.skip_pad(), JOY_BUTTON_BACK)


func test_words_follow_the_device_and_bindings() -> void:
	var labels := {"guard": "Guard", "skill": "Lid"}
	assert_eq(Tutorial.words("dodge", "kbd", labels)[1], "Shift")
	assert_eq(Tutorial.words("dodge", "pad", labels)[1], "RB")
	assert_eq(Tutorial.words("dodge", "touch", labels)[1], "Dodge")
	assert_eq(Tutorial.words("attack", "kbd", labels)[1], "Left click")
	assert_eq(Tutorial.words("skill", "touch", labels)[1], "Lid", "the hero's own button")
	assert_eq(Tutorial.words("guard", "touch", {"guard": "Aim"})[1], "Aim")
	Bindings.apply_one("dodge", {"key": KEY_V})
	assert_eq(Tutorial.words("dodge", "kbd", labels)[1], "V")
	for s in Tutorial.STEPS:
		for d in ["kbd", "pad", "touch"]:
			assert_ne(Tutorial.words(s, d, labels)[1], "—", "%s on %s" % [s, d])


func test_hidden_during_dialogue_and_pause() -> void:
	Game.save.seen.erase("intro_1_1")
	var t := _level()
	await wait_physics_frames(4)
	assert_not_null(level.dialogue_box, "the intro plays first")
	assert_false(t.visible)
	assert_lt(t._t, 0.05, "the welcome waits for it")
	level.dialogue_box.skip()
	await wait_physics_frames(4)
	assert_true(t.visible, "after the intro")
	level.pause()
	await wait_physics_frames(3)
	assert_false(t.visible)
	level.resume()


func test_resume() -> void:
	Game.save.seen["tip_move"] = true
	Game.save.seen["tip_camera"] = true
	var t := _level("1-1", {"level_id": "1-1", "hero_id": "totoy", "checkpoint_id": "cp1", "quarters": 8})
	assert_not_null(t)
	await wait_physics_frames(2)
	assert_eq([t.phase, t.step, t.progress_text()], ["step", "attack", "3 / 8"], "carries on, no second welcome")
	Game.save.seen.erase("tip_move")
	Game.save.seen.erase("tip_camera")
	assert_null(_level("1-1", {"level_id": "1-1", "hero_id": "totoy", "checkpoint_id": "cp1", "quarters": 8}),
			"a run from before the tutorial isn't interrupted")


func test_clearing_the_level_ends_it() -> void:
	var t: Tutorial = await _by_hand()
	level.cleared = true
	_run(t, 0.05)
	assert_eq(t.phase, "over")
	assert_true(Game.save.seen.has("tips_done"))
