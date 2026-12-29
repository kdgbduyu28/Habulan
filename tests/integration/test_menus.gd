extends GutTest
## The menu panels after the art pass: the level-end screen, the world map, the level panel,
## Tao's cart, equipment, journal, settings and what each frame focuses first.

var _real_save: SaveGame
var _real_hero := ""


func before_each() -> void:
	_real_save = Game.save
	_real_hero = Game.selected_hero
	Game.save = SaveGame.new()
	Game.selected_hero = "totoy"
	Game.last_scene_request = ""
	Game.last_summary = {}


func after_each() -> void:
	Game.save = _real_save
	Game.selected_hero = _real_hero
	Game.level_id = "dev-room"
	Game.reopen_map = false
	Game.last_summary = {}
	Game.apply_settings()
	get_tree().paused = false


func _texts(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for l in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


func _frame(content: Control, title := "Title") -> PanelFrame:
	var f := PanelFrame.make(title, content, Vector2(1280, 720))
	add_child_autofree(f)
	f.close_button.grab_focus.call_deferred()  # what the lobby and the level do
	return f


# --- level end -----------------------------------------------------------------------------------

func test_xp_steps() -> void:
	var one := ClearPanel.xp_steps({"level": 1, "xp": 15}, {"level": 1, "xp": 30})
	assert_eq(one, [{"level": 1, "from": 0.25, "to": 0.5}] as Array[Dictionary])
	var up := ClearPanel.xp_steps({"level": 1, "xp": 30}, {"level": 3, "xp": 70})
	assert_eq(up.size(), 3, "a fill per level touched")
	assert_eq(up[0], {"level": 1, "from": 0.5, "to": 1.0})
	assert_eq(up[1], {"level": 2, "from": 0.0, "to": 1.0})
	assert_eq(up[2], {"level": 3, "from": 0.0, "to": 0.5})
	var cap := ClearPanel.xp_steps({"level": Profile.LEVEL_CAP, "xp": 0}, {"level": Profile.LEVEL_CAP, "xp": 0})
	assert_eq(float(cap[0].to), 1.0, "a full bar at the cap")


func test_clear_panel_shows_the_run() -> void:
	Game.save.profile.xp = 50
	QuestBook.refresh(Game.save)
	var r := LevelResult.make("1-1", "totoy")
	r.outcome = "clear"
	r.time = 62.45
	r.add_find("gold", 34)
	r.add_find("wood", 2)
	r.add_secret("sec_folklore_1")
	var sum := Game.apply_result(r)
	var p := ClearPanel.new()
	p.setup(LevelLayout.parse(Db.level("1-1")), sum, Game.save)
	add_child_autofree(p)
	var text := "\n".join(_texts(p))
	for part in ["Old Footpath", "1:02.4", "+34", "+2", "+55 XP", "Quest done: The Old Footpath",
			"Secrets  1 / 1", "Hero extras  0 /"]:
		assert_true(text.contains(part), "'%s' is shown" % part)
	assert_eq(p.level_label.text, "Lv 1", "starts at the old level")
	assert_almost_eq(p.xp_bar.value, 50.0 / 60.0, 0.01)
	assert_eq(p.level_up.modulate.a, 0.0)
	p.set_process(false)
	for i in 40:
		p._process(0.1)
	assert_eq(p.level_label.text, "Lv 2", "ends at the new one")
	assert_almost_eq(p.xp_bar.value, 45.0 / 100.0, 0.01)
	assert_eq(p.level_up.modulate.a, 1.0, "with a level-up moment")
	await wait_frames(2)
	assert_true(p.continue_button.has_focus(), "Continue is focused")


func test_clear_panel_ignores_the_landing_press() -> void:
	var p := ClearPanel.new()
	p.setup(LevelLayout.parse(Db.level("1-1")), {}, Game.save)
	add_child_autofree(p)
	p.set_process(false)
	watch_signals(p)
	p.continue_button.pressed.emit()
	assert_signal_not_emitted(p, "continue_pressed", "the jump still held doesn't skip the screen")
	p._process(ClearPanel.GUARD)
	p.continue_button.pressed.emit()
	assert_signal_emitted(p, "continue_pressed")


func test_level_clear_is_banked_before_the_panel_and_once() -> void:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "totoy")
	await wait_physics_frames(1)
	level.result.add_find("gold", 4)
	level._on_exit(level.hero)
	assert_eq(Game.save.wallet.gold, 4, "banked at the exit")
	var p := level._clear_panel as ClearPanel
	assert_not_null(p)
	assert_true(_texts(p).has("+4"), "the panel shows the banked summary")
	p._age = 1.0
	p.replay_button.pressed.emit()
	p.continue_button.pressed.emit()
	assert_eq(Game.save.wallet.gold, 4, "never twice")
	assert_eq(int((Game.save.level_stats["dev-room"] as Dictionary).attempts), 1)


func test_lobby_toast_does_not_repeat_the_panel() -> void:
	var sum := {"outcome": "clear", "xp": 50, "gold": 34, "levels_gained": 1, "quests_done": []}
	assert_eq(Game.summary_text(sum), "", "the level-end screen said it all")
	sum.quests_done = ["m1"]
	assert_true(Game.summary_text(sum).contains("Ermitanyo"), "only where to claim")
	assert_false(Game.summary_text(sum).contains("34"))
	sum.outcome = "quit"
	assert_true(Game.summary_text(sum).contains("+34 gold"), "a quit had no screen")


# --- focus ------------------------------------------------------------------------------------------

func test_play_is_focused_and_named_once() -> void:
	var p := LevelPanel.new()
	p.setup(Game.save, "1-1")
	var f := _frame(p, "Old Footpath")
	await wait_frames(3)
	assert_true(p.play_button.has_focus(), "PLAY, not Close")
	assert_eq(_texts(f).count("Old Footpath"), 1, "the name is only the title")


func test_plain_content_still_focuses_close() -> void:
	var f := _frame(VBoxContainer.new())
	await wait_frames(3)
	assert_true(f.close_button.has_focus())


func test_map_focuses_the_next_level() -> void:
	Game.save.cleared["1-1"] = true
	var m := WorldMap.new()
	m.setup(Game.save)
	_frame(m)
	await wait_frames(3)
	assert_true((m.cards["1-2"] as Button).has_focus())


# --- world map ----------------------------------------------------------------------------------------

func test_dev_rooms_only_in_debug() -> void:
	var m := WorldMap.new()
	m.show_dev = false
	add_child_autofree(m)
	m.setup(Game.save)
	for id in Db.DEV_LEVELS:
		assert_false(m.cards.has(id), "%s hidden in a release" % id)
	assert_true(m.cards.has("1-1"))
	assert_false(_texts(m).has("Dev rooms"))


func test_map_badges_and_boss_art() -> void:
	Game.save.cleared["1-1"] = true
	var m := WorldMap.new()
	add_child_autofree(m)
	m.setup(Game.save)
	assert_not_null((m.cards["1-1"] as Button).get_node_or_null("Done"))
	assert_null((m.cards["1-2"] as Button).get_node_or_null("Done"))
	assert_null((m.cards["1-2"] as Button).get_node_or_null("Lock"))
	assert_not_null((m.cards["1-3"] as Button).get_node_or_null("Lock"))
	for w in range(3, 6):
		if Campaign.world_open(w):
			continue
		var art := (m.worlds[w] as Node).find_child("BossArt", true, false)
		assert_not_null(art, "world %d shows its boss" % w)
	assert_null((m.worlds[6] as Node).find_child("BossArt", true, false), "no drawing for world 6")


func test_world_buttons_jump_along_the_map() -> void:
	var m := WorldMap.new()
	m.show_dev = false
	m.size = Vector2(900, 560)
	add_child_autofree(m)
	m.setup(Game.save)
	await wait_process_frames(3)
	assert_eq(m.tabs.size(), 6)
	await wait_process_frames(3)
	assert_true(bool((m.tabs[1] as Button).get_meta("selected")), "a new save opens on World 1")
	assert_ne(m._name.text, "")
	m.show_world(3)
	await wait_process_frames(2)
	assert_true(bool((m.tabs[3] as Button).get_meta("selected")))
	assert_almost_eq((m.worlds[3] as Control).global_position.x, m._scroll.global_position.x, 2.0, "World 3 is at the left edge")
	assert_eq(m._name.text, str(Db.world(3).name))


# --- Tao, equipment, journal ----------------------------------------------------------------------------

func test_tao_filters() -> void:
	Game.selected_hero = "nene"
	var t := TaoPanel.new()
	add_child_autofree(t)
	t.setup(Game.save)
	assert_eq(t.filter, "nene", "opens on the selected hero")
	assert_true(bool((t._tabs["nene"] as Button).get_meta("selected")))
	var ids := t.listed_upgrades().map(func(d: Dictionary) -> String: return str(d.id))
	assert_eq(ids, ["strong_band", "better_pouch", "trick_pellets", "charm_pouch", "extra_quick_slot"],
			"Nene's and the shared ones")
	t.show_filter("shared")
	assert_eq(t.listed_upgrades().size(), 2)
	assert_false(bool((t._tabs["nene"] as Button).get_meta("selected")))
	t.show_filter("all")
	assert_eq(t.listed_upgrades().size(), Upgrades.stock(Game.save, 1).size(), "World 1 stock")
	for w in range(1, 6):
		Game.save.cleared["%d-B" % w] = true
	t.show_filter("all")
	assert_eq(t.listed_upgrades().size(), Db.upgrades().size(), "and every world's once its boss before is beaten")


func test_costs_show_what_is_short() -> void:
	Game.save.wallet.add("gold", 130)
	var parts := MenuKit.amounts({"gold": 120, "wood": 4}, Game.save.wallet)
	add_child_autofree(parts)
	assert_false(bool(parts.get_child(0).get_meta("short")), "gold is covered")
	assert_true(bool(parts.get_child(1).get_meta("short")), "wood isn't")
	assert_eq(MenuKit.shortfall({"gold": 120, "wood": 4}, Game.save.wallet), "Need 4 more wood")
	assert_eq(MenuKit.shortfall({"gold": 120}, Game.save.wallet), "")


func test_tao_says_when_the_bag_is_full() -> void:
	Game.save.wallet.add("gold", 500)
	Game.save.consumables["rice_cake"] = Consumables.CARRY_LIMIT
	var t := TaoPanel.new()
	add_child_autofree(t)
	t.setup(Game.save)
	assert_true(_texts(t).has("You can't carry more"))


func test_quick_slot_says_what_it_does() -> void:
	Game.save.consumables["rice_cake"] = 2
	var e := EquipmentPanel.new()
	add_child_autofree(e)
	e.setup(Game.save, "totoy")
	e.cycle_quick(0)
	assert_true(_texts(e).has("Rice cake  x2"))
	assert_true(_texts(e).has("Healing food: restores 1 heart."))
	e.show_hero("nene")
	assert_true(bool((e._tabs["nene"] as Button).get_meta("selected")))
	assert_false(bool((e._tabs["totoy"] as Button).get_meta("selected")))


func test_journal_progress_bar() -> void:
	QuestBook.accept(Game.save, "r_imps")
	(Game.save.quests["r_imps"] as Dictionary)["progress"] = 6
	var j := JournalPanel.new()
	add_child_autofree(j)
	j.setup(Game.save)
	var bars := j.find_children("Progress", "ProgressBar", true, false)
	var values := bars.map(func(b: ProgressBar) -> Array: return [b.value, b.max_value])
	assert_true(values.has([6.0, 15.0]), "imps 6 / 15: %s" % [values])


# --- settings -----------------------------------------------------------------------------------------------

func test_the_even_30_is_offered_on_phones_only() -> void:
	for phone in [true, false]:
		Display.handheld = phone
		var s := SettingsPanel.new()
		add_child_autofree(s)
		s.setup(Game.save)
		assert_eq(s.controls.has("steady_pace"), phone, "phone: %s" % phone)
	Display.handheld = false


func test_settings_cover_every_key_and_apply() -> void:
	var s := SettingsPanel.new()
	add_child_autofree(s)
	s.setup(Game.save)
	for key in SaveGame.SETTINGS_DEFAULTS:
		if key == "bindings" or (key == "fullscreen" and not Display.can_fullscreen()) \
				or (key == "steady_pace" and not Display.handheld):  # phones only: see the next test
			continue
		assert_true(s.controls.has(key), "%s has a control" % key)
	(s.controls["music_vol"] as HSlider).value = 0.4
	assert_almost_eq(float(Game.save.settings.music_vol), 0.4, 0.001)
	(s.controls["render_scale"] as HSlider).value = 0.75
	assert_almost_eq(get_tree().root.scaling_3d_scale, 0.75, 0.001, "applied at once")
	assert_eq(SettingsPanel._slider_text("render_scale", 0.75), "75%")
	var seen: Array = []
	for i in 3:
		s.cycle_choice("enemy_bars")
		seen.append(Game.save.settings.enemy_bars)
	assert_eq(seen, ["locked", "always", "combat"])
	s.cycle_choice("shadows")
	assert_eq((s.controls["shadows"] as Button).text, "Off")
	assert_eq(Display.shadow_level(), "off")
	var cb := s.controls["show_fps"] as CheckButton
	assert_eq(cb.get_theme_font("font"), UiKit.font(), "the game's font")


func test_pause_menu_opens_settings() -> void:
	Game.level_id = "1-1"
	var p := PauseMenu.new()
	add_child_autofree(p)
	await wait_frames(2)
	assert_true(p._resume.has_focus(), "Resume first")
	assert_true(_texts(p).has("Old Footpath"))
	var s := p.open_settings()
	await wait_frames(3)
	assert_true(s.is_ancestor_of(get_viewport().gui_get_focus_owner()), "focus starts in the settings")
	p.back()
	await wait_frames(2)
	assert_null(p.settings_frame)
	assert_true(p._resume.has_focus())


func test_the_first_skill_point_is_pointed_out_once() -> void:
	var real := Game.save
	Game.save = SaveGame.new()
	Game.save.seen["intro"] = true
	Game.save.profile.level = 2
	for i in 2:
		var l: Node = (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate()
		add_child_autofree(l)
		await wait_physics_frames(3)
		assert_eq(l._dialogues, 1 - i, "only on the first visit")
		l.queue_free()
		await wait_physics_frames(2)
	assert_true(Game.save.seen.has("skills_hint"))
	Game.save = real


func test_moves_page_shows_every_move_with_the_players_buttons() -> void:
	var labels := {"totoy": {"guard": "Guard", "skill": "Lid"}, "nene": {"guard": "Aim", "skill": "Ammo"},
			"teks": {"guard": "Cast", "skill": "Spell"}}
	for h: String in labels:
		assert_gt(MovesPanel.moves(h).size(), 6, h)
		assert_eq(MovesPanel.skill_moves(h).size(), 3, h)
		for d: String in ["touch", "pad", "kbd"]:
			for m: Dictionary in MovesPanel.moves(h):
				var k := MovesPanel.keys(str(m.keys), d, labels[h])
				assert_false(k.contains("{") or k.contains("—") or k == "", "%s %s %s: %s" % [h, d, m.name, k])
	assert_eq(MovesPanel.keys("Hold {skill}", "touch", labels.teks), "Hold Spell")
	assert_eq(MovesPanel.keys("{guard}", "kbd", labels.nene), Tutorial.key_name("aim", "kbd"))


func test_pause_menu_opens_the_moves_page() -> void:
	Game.level_id = "1-1"
	var real := Game.save
	Game.save = SaveGame.new()
	Game.save.profile.level = 30
	var p := PauseMenu.new()
	p.hero_id = "totoy"
	p.labels = {"guard": "Guard", "skill": "Lid"}
	p.device = "touch"
	add_child_autofree(p)
	await wait_frames(2)
	var m := p.open_moves()
	await wait_frames(3)
	assert_eq(m.rows.size(), MovesPanel.moves("totoy").size() + 3)
	assert_true(m.rows[0].has_focus(), "a pad can scroll from the top")
	assert_true(_texts(m).has("Hold Guard, Attack"))
	assert_true(_texts(m).has("Learn it in camp"))
	p.back()
	await wait_frames(2)
	assert_null(p.moves_frame)
	assert_true(p._resume.has_focus())
	Game.save = real
