extends GutTest
## The campfire lobby (Plan 3 Task 7, settings in Task 11). Every test runs on a fresh
## Game.save; the old save and hero come back in after_each. Input is driven through the
## lobby's methods (no mouse raycasts).

var _real_save: SaveGame
var _real_hero := ""


func before_each() -> void:
	_real_save = Game.save
	_real_hero = Game.selected_hero
	Game.save = SaveGame.new()
	Game.selected_hero = "totoy"
	Game.reopen_map = false


func after_each() -> void:
	Game.save = _real_save
	Game.selected_hero = _real_hero
	Game.reopen_map = false
	get_tree().paused = false


## A lobby on the current Game.save. `skip_intro` marks the intro as seen first.
func _lobby(skip_intro := true) -> Lobby3D:
	if skip_intro:
		Game.save.seen["intro"] = true
	var l := (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate() as Lobby3D
	add_child_autofree(l)
	return l


func test_three_heroes_and_two_npcs_present() -> void:
	var l := _lobby()
	assert_eq(l.seats.size(), 3)
	for id in Db.HERO_IDS:
		assert_true(l.seats.has(id), "%s has a seat" % id)
		var fig: Node = (l.seats[id] as Node3D).get_node_or_null("Figure")
		assert_true(fig is Figure, "%s is a Figure" % id)
		assert_not_null((l.seats[id] as Node3D).get_node_or_null("Pick"), "%s can be tapped" % id)
	assert_true(l.npcs.has("ermitanyo"))
	assert_true(l.npcs.has("tao"))
	assert_not_null(l.campfire)
	assert_not_null(l.campfire.light, "the fire has its flickering light")


func test_select_hero_persists() -> void:
	var l := _lobby()
	var before := Game.persist_count
	l.select_hero("teks", false)
	assert_eq(l.selected(), "teks")
	assert_eq(Game.save.selected_hero, "teks", "written to the save")
	assert_eq(Game.selected_hero, "teks")
	assert_gt(Game.persist_count, before, "persisted")
	assert_true(l.is_standing("teks"))
	assert_false(l.is_standing("totoy"), "the previous hero sits down")
	assert_eq(l.hero_card.hero_id, "teks", "the hero card follows")
	l.cycle_hero(1)
	assert_eq(l.selected(), "totoy", "right from Teks wraps to Totoy")
	l.activate("nene")
	assert_eq(Game.save.selected_hero, "nene", "a tap on a seat selects")
	var again := _lobby()
	assert_eq(again.selected(), "nene", "a new lobby remembers the choice")


func test_exit_hidden_on_web() -> void:
	var l := _lobby()
	assert_true(l.exit_button.visible, "desktop / Android show Exit")
	l.is_web = true
	l.refresh()
	assert_false(l.exit_button.visible, "web hides Exit")
	l.back()
	assert_eq(l.panel_count(), 0, "Back with nothing open never asks Exit? on web")
	l.is_web = false
	l.back()
	assert_eq(l.panel_count(), 1, "elsewhere Back asks Exit?")
	assert_true(bool(l._stack.back().get_meta("exit_prompt", false)))
	l.back()
	assert_eq(l.panel_count(), 0, "Back again closes the prompt")


func test_intro_plays_once() -> void:
	var first := _lobby(false)
	assert_true(first.played_intro, "a new save plays the intro")
	assert_true(Game.save.seen.has("intro"), "remembered in save.seen")
	get_tree().paused = false
	var second := _lobby(false)
	assert_false(second.played_intro, "never again")


func test_start_opens_map() -> void:
	var l := _lobby()
	var map := l.start_adventure()
	assert_true(map is WorldMap)
	assert_eq(l.panel_count(), 1)
	assert_true(l.top_content() is WorldMap, "the world map is the top panel")
	l.back()
	assert_eq(l.panel_count(), 0, "Back closes it")
	l.activate("ermitanyo")
	assert_true(l.top_content() is JournalPanel, "Ermitanyo opens the journal")
	l.back()
	l.activate("tao")
	assert_true(l.top_content() is TaoPanel, "Tao opens his upgrades")



func test_version_tap_5_opens_stats() -> void:
	Game.save.level_stats = {"dev-room": {"attempts": 3, "clears": 1, "best_time": 62.45, "deaths": 2,
			"heroes": {"totoy": 2, "nene": 1}, "extras_found": 1}}
	var l := _lobby()
	var settings := l.open_settings()
	assert_true(l.top_content() is SettingsPanel)
	for i in 4:
		settings.tap_version()
	assert_true(l.top_content() is SettingsPanel, "four taps do nothing")
	settings.tap_version()
	assert_true(l.top_content() is StatsPanel, "the fifth opens the stats screen")
	var stats := l.top_content() as StatsPanel
	assert_true(stats.rows.has("dev-room"))
	var text := (stats.rows["dev-room"] as Label).text
	for part in ["attempts 3", "clears 1", "best 1:02.4", "deaths 2", "totoy 2", "extras 1"]:
		assert_true(text.contains(part), "%s in '%s'" % [part, text])
	l.back()
	assert_true(l.top_content() is SettingsPanel, "Back returns to Settings")


func test_start_not_focused_behind_reopened_map() -> void:
	Game.reopen_map = true
	var l := _lobby()
	await wait_frames(2)
	assert_eq(l.panel_count(), 1, "the map reopens after a level")
	assert_false(l.start_button.has_focus(), "START is not focused behind the map")
	assert_eq(l.start_button.focus_mode, Control.FOCUS_NONE, "nor reachable by arrows")
	for id in l.menu_buttons:
		assert_eq((l.menu_buttons[id] as Button).focus_mode, Control.FOCUS_NONE, "%s behind the dimmer" % id)
	l.back()
	await wait_frames(2)
	assert_eq(l.panel_count(), 0)
	assert_eq(l.start_button.focus_mode, Control.FOCUS_ALL, "focusable again")
	assert_true(l.start_button.has_focus(), "START takes focus once the stack is empty")


func test_remap_capture_has_cancel() -> void:
	var l := _lobby()
	var s := l.open_settings()
	assert_null(s.cancel_button)
	s.start_capture("jump")
	assert_eq(s.waiting_for, "jump")
	assert_not_null(s.cancel_button, "a visible Cancel while waiting")
	s.cancel_button.pressed.emit()
	assert_eq(s.waiting_for, "", "cancelled without a key")
	assert_null(s.cancel_button)
