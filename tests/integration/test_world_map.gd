extends GutTest
## World map and level panel (Plan 3 Task 8) on a fresh Game.save. PLAY is recorded by
## Game.last_scene_request under GUT instead of changing scene.

var _real_save: SaveGame
var _real_hero := ""


func before_each() -> void:
	_real_save = Game.save
	_real_hero = Game.selected_hero
	Game.save = SaveGame.new()
	Game.selected_hero = "totoy"
	Game.last_scene_request = ""


func after_each() -> void:
	Game.save = _real_save
	Game.selected_hero = _real_hero
	Game.level_id = "dev-room"
	Game.reopen_map = false
	get_tree().paused = false


func _map() -> WorldMap:
	var m := WorldMap.new()
	add_child_autofree(m)
	m.setup(Game.save)
	return m


func test_world1_cards_and_coming_soon() -> void:
	var m := _map()
	assert_eq(m.world_count(), 6, "six world panels")
	assert_eq(m.world_status(1), "open")
	assert_ne(m.world_status(2), "coming_soon", "World 2 is built")
	for w in range(3, 7):
		assert_eq(m.world_status(w) == "coming_soon", not Campaign.world_open(w), "world %d" % w)
	var ids := ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B"]
	for id in ids:
		assert_true(m.cards.has(id), "%s has a card" % id)
		var info := m.card_info(id)
		assert_false(str(info.name).is_empty())
		# No World 1 layouts exist before Plan 4: every card reads "Coming soon".
		var want := "open" if Campaign.is_playable(id) else "coming_soon"
		if Campaign.is_playable(id) and not Campaign.is_unlocked(Game.save, id):
			want = "locked"
		assert_eq(str(info.status), want, "%s status" % id)
		assert_eq((m.cards[id] as Button).disabled, want != "open")
	assert_eq(str(m.card_info("1-1").name), "Old Footpath")
	if not Campaign.is_playable("1-1"):
		assert_null(m.open_level("1-1"), "a coming-soon card opens nothing")


func test_locked_until_previous_cleared() -> void:
	var m := _map()
	assert_true(bool(m.card_info("1-1").unlocked), "the first level is open")
	assert_false(bool(m.card_info("1-2").unlocked), "1-2 waits for 1-1")
	Game.save.cleared["1-1"] = true
	m.refresh()
	assert_true(bool(m.card_info("1-2").unlocked))
	assert_false(bool(m.card_info("1-3").unlocked))
	# The status rule itself, with a playable card.
	assert_eq(WorldMap.status_for({"playable": true, "unlocked": false}), "locked", "padlock")
	assert_eq(WorldMap.status_for({"playable": true, "unlocked": true}), "open")
	assert_eq(WorldMap.status_for({"playable": false, "unlocked": true}), "coming_soon")


func test_panel_uses_the_lobby_hero() -> void:
	Game.select_hero("nene")
	var m := _map()
	var got: Array = []
	m.level_requested.connect(func(p: LevelPanel) -> void: got.append(p))
	var panel := m.open_level("dev-room")
	assert_not_null(panel)
	add_child_autofree(panel)
	assert_eq(got.size(), 1, "the lobby is asked to show it")
	assert_eq(panel.hero_id, "nene", "the lobby's hero")
	assert_eq(panel.hero_label.text, "Playing as Nene Tirador")
	var buttons := panel.find_children("*", "Button", true, false)
	assert_eq(buttons, [panel.play_button], "PLAY is the only button: no second hero choice")
	panel.press_play()
	assert_eq(Game.last_scene_request, Game.LEVEL, "PLAY starts the level")
	assert_eq(Game.level_id, "dev-room")
	assert_eq(Game.selected_hero, "nene")
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	await wait_physics_frames(2)
	assert_eq(level.hero.hero_id, "nene", "the level starts with the lobby's hero")
	Game.save.seen["intro"] = true
	var lobby := (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate() as Lobby3D
	add_child_autofree(lobby)
	assert_eq(lobby.selected(), "nene", "the lobby remembers it afterwards")


func test_dev_rooms_playable() -> void:
	var m := _map()
	assert_eq(m.dev_room_ids(), Array(Db.DEV_LEVELS))
	for id in Db.DEV_LEVELS:
		assert_true(m.cards.has(id), "%s on the strip" % id)
		assert_eq(str(m.card_info(id).status), "open", "%s is always open" % id)
		var panel := m.open_level(id)
		assert_not_null(panel, "%s opens its panel" % id)
		if panel != null:
			add_child_autofree(panel)
			assert_true(panel.can_play())


func test_extras_slots_render_found() -> void:
	Game.save.extras[LevelResult.marker_key("dev-puzzles", "extra_nene_cage")] = true
	var m := _map()
	var list: Array = m.slots.get("dev-puzzles", [])
	assert_eq(list.size(), 4, "totoy 1, nene 2, teks 1")
	var found := 0
	for s in list:
		var p := s as Panel
		if bool(p.get_meta("found")):
			found += 1
			assert_eq(str(p.get_meta("hero")), "nene")
			var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
			assert_eq(sb.bg_color, Db.hex_color(str(Db.hero_def("nene").color)), "filled in Nene's gold")
		else:
			assert_eq(p.get_child_count(), 1, "an empty slot shows the hero's initial")
	assert_eq(found, 1)
	var panel := m.open_level("dev-puzzles")
	add_child_autofree(panel)
	assert_true(panel.rec_label.text.begins_with("Recommended Lv 1"), panel.rec_label.text)
