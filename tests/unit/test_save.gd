extends GutTest
## SaveGame v3: every field round-trips through JSON, old saves start new, corrupt saves are
## backed up, unknown keys survive, and the resume record comes back.

const TMP := "user://test_save_v3.json"


func after_each() -> void:
	for q in [TMP, TMP + ".bak", TMP + ".tmp"]:
		if FileAccess.file_exists(q):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(q))


## Through real JSON text, the way the game writes it.
func _json_trip(s: SaveGame) -> SaveGame:
	var parsed: Variant = JSON.parse_string(JSON.stringify(s.to_dict()))
	assert_true(parsed is Dictionary)
	return SaveGame.from_dict(parsed)


func test_round_trip_every_field() -> void:
	var s := SaveGame.new()
	s.profile.add_xp(60 + 30)
	s.profile.add_heart_piece()
	s.profile.add_container()
	s.wallet.add("gold", 321)
	s.wallet.add("wood", 4)
	s.wallet.add("metal_scraps", 2)
	s.wallet.add("spirit_dust", 9)
	s.upgrades = {"arnis_grip": true}
	s.charms = {"owned": {"iron_charm": true}, "equipped": {"totoy": ["iron_charm"]}}
	s.consumables = {"rice_cake": 3}
	s.quick = {"nene": ["rice_cake"]}
	s.selected_hero = "teks"
	s.cleared = {"1-1": true}
	s.extras = {"1-1:extra_totoy": true}
	s.secrets = {"1-2:cache": true}
	s.quests = {"m1": {"accepted": true, "progress": 1, "done": true, "claimed": false}}
	s.level_stats = {"1-1": {"attempts": 2, "clears": 1}}
	s.bestiary = {"forest_imp": 12}
	s.folklore = {"page_aswang": true}
	s.seen = {"intro": true}
	s.opened = {"1-2/chest_cache": true, "dev-puzzles/chest": true}
	s.settings["cam_sens"] = 1.5
	s.settings["difficulty"] = "story"
	s.resume = {"level_id": "dev-room", "hero_id": "nene", "checkpoint_id": "cp1", "quarters": 7}
	var r := _json_trip(s)
	assert_eq(r.profile.level, 2)
	assert_eq(r.profile.xp, 30)
	assert_eq(r.profile.heart_pieces, 1)
	assert_eq(r.profile.max_quarters, 16)
	assert_eq(r.wallet.gold, 321)
	assert_eq(r.wallet.amount("wood"), 4)
	assert_eq(r.wallet.amount("metal_scraps"), 2)
	assert_eq(r.wallet.amount("spirit_dust"), 9)
	assert_eq(r.upgrades, {"arnis_grip": true})
	assert_eq(r.charms.owned, {"iron_charm": true})
	assert_eq(r.charms.equipped.totoy, ["iron_charm"])
	assert_eq(int(r.consumables.rice_cake), 3)
	assert_eq(r.quick.nene, ["rice_cake"])
	assert_eq(r.selected_hero, "teks")
	assert_eq(r.cleared, {"1-1": true})
	assert_eq(r.extras, {"1-1:extra_totoy": true})
	assert_eq(r.secrets, {"1-2:cache": true})
	assert_true(bool(r.quests.m1.done))
	assert_eq(int(r.quests.m1.progress), 1)
	assert_eq(int(r.level_stats["1-1"].attempts), 2)
	assert_eq(int(r.bestiary.forest_imp), 12)
	assert_eq(r.folklore, {"page_aswang": true})
	assert_eq(r.seen, {"intro": true})
	assert_eq(r.opened, {"1-2/chest_cache": true, "dev-puzzles/chest": true})
	assert_almost_eq(float(r.settings.cam_sens), 1.5, 0.0001)
	assert_eq(str(r.settings.difficulty), "story")
	assert_eq(str(r.resume.checkpoint_id), "cp1")


func test_old_version_starts_new() -> void:
	for old in [{"version": 2, "coins": 999, "active_hero": "teks", "roster": {}},
			{"version": 1, "gold": 999}, {}]:
		var r := SaveGame.from_dict(old)
		assert_eq(r.wallet.gold, 0)
		assert_eq(r.profile.level, 1)
		assert_eq(r.selected_hero, "totoy")
		assert_true(r.resume.is_empty())
		assert_true(r._extra_keys.is_empty(), "an old save's keys are not carried over")
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "coins": 50}))
	f.close()
	assert_eq(SaveGame.load_from(TMP).wallet.gold, 0, "an older file loads as a new game")
	assert_false(FileAccess.file_exists(TMP + ".bak"), "an old (readable) save is not a corrupt one")
	assert_eq(SaveGame.load_from("user://no_such_save.json").profile.level, 1, "missing -> new")


func test_corrupt_backed_up() -> void:
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var s := SaveGame.load_from(TMP)
	assert_eq(s.wallet.gold, 0)
	assert_true(FileAccess.file_exists(TMP + ".bak"))
	assert_eq(FileAccess.get_file_as_string(TMP + ".bak"), "{not json")


func test_unknown_keys_survive() -> void:
	var d := SaveGame.new().to_dict()
	d["version"] = SaveGame.VERSION + 1
	d["pets"] = {"kalabaw": 2}
	d["world_2_shop"] = ["a", "b"]
	var r := SaveGame.from_dict(d)
	assert_eq(r.selected_hero, "totoy", "a newer save still loads")
	r.wallet.add("gold", 5)
	assert_eq(OK, r.save_to(TMP))
	var back := SaveGame.load_from(TMP)
	var out := back.to_dict()
	assert_true(out.has("pets"), "unknown keys are written back")
	assert_eq(int(out.pets.kalabaw), 2)
	assert_eq(out.world_2_shop, ["a", "b"])
	assert_eq(back.wallet.gold, 5)
	assert_eq(int(out.version), SaveGame.VERSION)


func test_resume_record_round_trip() -> void:
	var s := SaveGame.new()
	assert_true(s.resume.is_empty(), "no record by default")
	s.resume = {
		"level_id": "dev-puzzles", "hero_id": "nene", "checkpoint_id": "cp_mid", "quarters": 9,
		"result": {"level_id": "dev-puzzles", "hero_id": "nene", "gold": 14,
				"mats": {"wood": 2}, "extras": ["extra_nene_cage"]},
	}
	assert_eq(OK, s.save_to(TMP))
	var r := SaveGame.load_from(TMP)
	assert_eq(str(r.resume.level_id), "dev-puzzles")
	assert_eq(str(r.resume.hero_id), "nene")
	assert_eq(str(r.resume.checkpoint_id), "cp_mid")
	assert_eq(int(r.resume.quarters), 9)
	assert_eq(int(r.resume.result.gold), 14)
	assert_eq(int(r.resume.result.mats.wood), 2)
	assert_eq(r.resume.result.extras, ["extra_nene_cage"])
	r.resume = {}
	var cleared := SaveGame.from_dict(r.to_dict())
	assert_true(cleared.resume.is_empty(), "\"No\" clears the record")


# --- Task 11: settings and accessibility ------------------------------------------------------

func test_settings_defaults() -> void:
	var want := {
		"music": true, "sfx": true, "cam_sens": 1.0, "cam_invert_y": false, "shake": true,
		"cam_distance": 1.0, "cam_recenter": true,
		"vibration": true, "damage_numbers": true, "subtitle_size": "normal",
		"touch_auto_lock": true, "aim_assist": true, "difficulty": "normal", "quality": "",
		"enemy_bars": "combat", "low_health_pulse": true, "control_tips": true,
		"music_vol": 1.0, "sfx_vol": 1.0,
		"shadows": "auto", "render_scale": 1.0, "auto_scale": true, "steady_pace": true, "antialias": "auto", "fps_limit": "off",
		"show_fps": false, "fullscreen": false,
		"bindings": {},
	}
	var s := SaveGame.new()
	for k in want:
		assert_true(s.settings.has(k), "default %s" % k)
		assert_eq(typeof(s.settings[k]) == TYPE_FLOAT or typeof(s.settings[k]) == TYPE_INT,
				typeof(want[k]) == TYPE_FLOAT, "%s kind" % k)
		assert_eq(str(s.settings[k]), str(want[k]), "%s value" % k)
	assert_eq(s.settings.size(), want.size(), "no other keys")
	assert_false("settings" in Game, "Game.settings is gone: every read goes through Game.save.settings")


func _has_key(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and int((ev as InputEventKey).physical_keycode) == code:
			return true
	return false


func _has_joy(action: String, button: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == button:
			return true
	return false


func test_binding_applies_to_inputmap() -> void:
	var s := SaveGame.new()
	assert_true(_has_key("jump", KEY_SPACE), "project default")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_J
	k.pressed = true
	assert_true(Bindings.bind(s, "jump", k))
	assert_eq(int((s.settings.bindings.jump as Dictionary).key), KEY_J, "written to bindings")
	assert_true(_has_key("jump", KEY_J), "applied at once")
	assert_false(_has_key("jump", KEY_SPACE), "the old key is replaced")
	assert_true(_has_joy("jump", JOY_BUTTON_B), "the pad button is kept")
	var j := InputEventJoypadButton.new()
	j.button_index = JOY_BUTTON_Y
	j.pressed = true
	assert_true(Bindings.bind(s, "jump", j))
	assert_true(_has_joy("jump", JOY_BUTTON_Y))
	assert_false(_has_joy("jump", JOY_BUTTON_B))
	assert_true(_has_key("jump", KEY_J), "the key binding stays")
	# On boot: a saved binding is applied from the save.
	InputMap.load_from_project_settings()
	var r := _json_trip(s)
	Bindings.apply(r.settings.bindings)
	assert_true(_has_key("jump", KEY_J), "re-applied from a loaded save")
	assert_true(_has_joy("jump", JOY_BUTTON_Y))
	InputMap.load_from_project_settings()


func test_reset_bindings() -> void:
	var s := SaveGame.new()
	var k := InputEventKey.new()
	k.physical_keycode = KEY_K
	Bindings.bind(s, "interact", k)
	assert_false(_has_key("interact", KEY_E))
	Bindings.reset(s)
	assert_true((s.settings.bindings as Dictionary).is_empty(), "saved bindings dropped")
	assert_true(_has_key("interact", KEY_E), "the project.godot key is back")
	assert_false(_has_key("interact", KEY_K))


func test_story_slows_windup() -> void:
	var old: Variant = Game.save.settings.get("difficulty", "normal")
	var base := float(Db.enemy("forest_imp").windup)
	Game.save.settings["difficulty"] = "normal"
	var normal := autofree(Enemy.new()) as Enemy
	normal.setup("forest_imp")
	assert_almost_eq(normal.windup_time(), base, 0.0001)
	Game.save.settings["difficulty"] = "story"
	var story := autofree(Enemy.new()) as Enemy
	story.setup("forest_imp")
	assert_almost_eq(story.windup_time(), base * 1.25, 0.0001, "story: wind-ups x1.25")
	assert_almost_eq(float(Db.enemy("forest_imp").windup), base, 0.0001, "the Db cache is untouched")
	assert_almost_eq(Loadout.build(Game.save, "totoy").taken_mult, 0.75 * 0.5, 0.0001, "and damage taken x0.5")
	Game.save.settings["difficulty"] = old


func test_flags_round_trip() -> void:
	var s := SaveGame.new()
	assert_eq(s.flags, {}, "a new save has no flags")
	s.flags = {"shortcut_1_4": true, "off": false}
	var back := _json_trip(s)
	assert_eq(back.flags, {"shortcut_1_4": true}, "set flags come back; false ones are dropped")
	var r := LevelResult.make("1-4", "nene")
	r.set_flag("shortcut_1_4")
	r.outcome = "quit"
	var fresh := SaveGame.new()
	r.apply(fresh)
	assert_true(fresh.flags.has("shortcut_1_4"), "a run's flags apply on any outcome")
	assert_true(LevelResult.from_dict(r.to_dict()).flags.has("shortcut_1_4"), "and survive a resume record")
	assert_false(fresh._extra_keys.has("flags"), "flags is a known key")
