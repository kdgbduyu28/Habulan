extends GutTest
## Pause, autosave and checkpoint resume (Plan 3 Task 9) on a fresh Game.save. Scene changes
## are recorded (Game.last_scene_request) instead of happening under GUT.

var _real_save: SaveGame
var _real_hero := ""
var level: Level


func before_each() -> void:
	_real_save = Game.save
	_real_hero = Game.selected_hero
	Game.save = SaveGame.new()
	Game.save.seen["intro"] = true
	Game.selected_hero = "totoy"
	Game.pending_resume = {}
	Game.last_scene_request = ""
	Game.reopen_map = false


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save
	Game.selected_hero = _real_hero
	Game.level_id = "dev-room"
	Game.pending_resume = {}
	Game.reopen_map = false


func _level(id: String, hero := "totoy") -> Level:
	if level != null and is_instance_valid(level):
		for region in level.find_children("*", "NavigationRegion3D", true, false):
			(region as NavigationRegion3D).enabled = false
		level.queue_free()
		await wait_physics_frames(1)
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(id, hero)
	await wait_physics_frames(1)
	return level


func _lobby() -> Lobby3D:
	var l := (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate() as Lobby3D
	add_child_autofree(l)
	return l


func test_checkpoint_writes_resume() -> void:
	await _level("dev-room")
	level.hero.vitals.quarters = 7
	level.result.add_find("gold", 5)
	var before := Game.persist_count
	var cp := level.world.get_node("Objects/cp1") as Checkpoint
	cp.reached.emit(level.hero)
	var rec := Game.save.resume
	assert_eq(str(rec.get("level_id")), "dev-room")
	assert_eq(str(rec.get("hero_id")), "totoy")
	assert_eq(str(rec.get("checkpoint_id")), "cp1")
	assert_eq(int(rec.get("quarters")), 7 + Level.CHECKPOINT_HEAL, "a first checkpoint heals a heart")
	assert_true(rec.get("result") is Dictionary)
	assert_eq(int((rec.result as Dictionary).get("gold")), 5, "the run's finds so far")
	assert_gt(Game.persist_count, before, "persisted at once")


func test_resume_offer_restores_checkpoint() -> void:
	await _level("dev-room")
	level.hero.vitals.quarters = 6
	level.result.add_find("gold", 9)
	level.result.add_find("wood", 2)
	level.result.add_kill("forest_imp", 1)
	var cp := level.world.get_node("Objects/cp1") as Checkpoint
	cp.reached.emit(level.hero)
	var cp_pos := cp.global_position
	# "The app is killed": a new lobby finds the record and offers it.
	for region in level.find_children("*", "NavigationRegion3D", true, false):
		(region as NavigationRegion3D).enabled = false
	level.queue_free()
	level = null
	await wait_physics_frames(1)
	assert_true(Game.has_resume())
	var lobby := _lobby()
	assert_true(lobby.has_resume_prompt(), "the lobby offers to resume")
	assert_false(Game.resume_level_name().is_empty())
	assert_eq(str(lobby.resume_prompt.get_meta("text")), "Resume %s at checkpoint?" % Game.resume_level_name())
	lobby.accept_resume()
	assert_false(lobby.has_resume_prompt())
	assert_eq(Game.last_scene_request, Game.LEVEL, "Resume starts the level")
	assert_eq(Game.level_id, "dev-room")
	assert_eq(Game.selected_hero, "totoy")
	assert_false(Game.pending_resume.is_empty(), "handed to the next Level")
	# The Level scene takes the record on load (as after the scene change).
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	await wait_physics_frames(2)
	assert_true(Game.pending_resume.is_empty(), "taken once")
	assert_lt(level.hero.global_position.distance_to(cp_pos), 0.6, "back at the checkpoint")
	assert_eq(level.hero.vitals.quarters, 6 + Level.CHECKPOINT_HEAL, "with the saved hearts (the first touch healed one)")
	assert_true((level.world.get_node("Objects/cp1") as Checkpoint).active, "the checkpoint is lit")
	assert_lt(level.respawn.origin.distance_to(cp_pos), 0.1, "and is the respawn point")
	assert_eq(level.result.gold, 9, "finds since the level started come back")
	assert_eq(int(level.result.mats.get("wood", 0)), 2)
	assert_eq(int(level.result.kills.get("forest_imp", 0)), 1)
	assert_eq(level.result.outcome, "in_progress")


func test_discard_clears_resume() -> void:
	Game.save.resume = {"level_id": "dev-room", "hero_id": "nene", "checkpoint_id": "cp1",
			"quarters": 8, "result": LevelResult.make("dev-room", "nene").to_dict()}
	var lobby := _lobby()
	assert_true(lobby.has_resume_prompt())
	var before := Game.persist_count
	lobby.discard_resume()
	assert_true(Game.save.resume.is_empty(), "No clears the record")
	assert_gt(Game.persist_count, before, "and persists")
	assert_false(lobby.has_resume_prompt())
	assert_eq(Game.last_scene_request, "", "no level starts")
	assert_false(Game.has_resume())
	var again := _lobby()
	assert_false(again.has_resume_prompt(), "never offered again")


func test_quit_to_lobby_applies_quit_result() -> void:
	await _level("dev-room")
	level.result.add_find("gold", 12)
	level.result.add_find("metal_scraps", 1)
	(level.world.get_node("Objects/cp1") as Checkpoint).reached.emit(level.hero)
	assert_false(Game.save.resume.is_empty())
	level.pause()
	assert_true(get_tree().paused)
	assert_not_null(level._pause_menu)
	level._pause_menu.quit_pressed.emit()
	assert_false(get_tree().paused, "unpaused")
	assert_eq(Game.save.wallet.gold, 12, "gold kept")
	assert_eq(Game.save.wallet.amount("metal_scraps"), 1, "materials kept")
	assert_false(Game.save.cleared.has("dev-room"), "not cleared")
	assert_true(Game.save.resume.is_empty(), "the resume record goes")
	assert_eq(Game.last_scene_request, Game.LOBBY, "back to the lobby")
	assert_null(level.result, "applied once")
	assert_eq(int((Game.save.level_stats.get("dev-room", {}) as Dictionary).get("attempts", 0)), 1)


func test_collected_markers_not_rebuilt_on_resume() -> void:
	var r := LevelResult.make("test-puzzles", "nene")
	r.add_extra("extra_nene")
	for id in ["chest", "heart", "extra_nene"]:
		r.mark_taken(id)
	r.add_opened("chest")
	r.add_opened("heart")
	r.add_find("gold", 30)
	var rec := {"level_id": "test-puzzles", "hero_id": "nene", "checkpoint_id": "", "quarters": 9,
			"result": r.to_dict()}
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-puzzles", "nene", rec)
	await wait_physics_frames(1)
	var objects := level.world.get_node("Objects")
	var chest := objects.get_node_or_null("chest") as Chest
	assert_not_null(chest, "the chest stays, open and empty")
	assert_true(chest.is_open(), "already opened in this run")
	assert_null(objects.get_node_or_null("heart"), "the heart container is not rebuilt")
	assert_null(objects.get_node_or_null("extra_nene"), "the extra is not rebuilt")
	assert_true(level.found_extras.has("extra_nene"), "and still counts as found")
	assert_eq(level.hero.vitals.quarters, 9)
	assert_eq(level.result.gold, 30)
	assert_not_null(objects.get_node_or_null("sw_post"), "untouched markers are built")


func test_clear_banks_and_drops_resume() -> void:
	await _level("dev-room")
	level.result.add_find("gold", 4)
	(level.world.get_node("Objects/cp1") as Checkpoint).reached.emit(level.hero)
	assert_false(Game.save.resume.is_empty())
	(level.world.get_node("Objects/exit") as LevelExit).reached.emit(level.hero)
	assert_true(level.cleared)
	assert_true(Game.save.resume.is_empty(), "a cleared level is never offered for resume")
	assert_eq(Game.save.wallet.gold, 4, "the clear is banked at the exit")
	assert_null(level.result)
	assert_eq(int((Game.save.level_stats["dev-room"] as Dictionary).clears), 1)
	level._continue()
	level._continue()
	assert_eq(Game.last_scene_request, Game.LOBBY, "Continue only leaves")
	assert_eq(Game.save.wallet.gold, 4, "applied once")
	assert_eq(int((Game.save.level_stats["dev-room"] as Dictionary).attempts), 1)


func test_flag_gate_open_on_replay() -> void:
	await _level("test-lantern")
	var gate := level.world.get_node("Objects/short_gate") as Gate
	assert_eq(gate.flag, "test_shortcut")
	await wait_physics_frames(2)
	assert_false(gate.is_open(), "closed on a first run")
	(level.world.get_node("Objects/sw_flag") as Switch).take_hit(_melee())
	assert_true(level.result.flags.has("test_shortcut"), "the switch sets the flag on the result")
	assert_false(Game.save.flags.has("test_shortcut"), "not in the save before the run ends")
	level.pause()
	level._pause_menu.quit_pressed.emit()
	assert_true(Game.save.flags.has("test_shortcut"), "applied on any outcome (a quit here)")
	await _level("test-lantern")
	var again := level.world.get_node("Objects/short_gate") as Gate
	assert_true(again.is_open(), "open at load on the replay")
	assert_eq(again.collision_layer, 0, "and passable at once")
	await wait_physics_frames(3)
	assert_true(again.is_open(), "it stays open with no sources")


func test_secret_marker_counts_once() -> void:
	await _level("test-lantern")
	var stone := level.world.get_node("Objects/sec_test") as Pickup
	assert_eq(stone.kind, "secret")
	stone.collect()
	assert_has(Array(level.result.secrets), "sec_test")
	assert_has(Array(level.result.opened), "sec_test")
	level.pause()
	level._pause_menu.quit_pressed.emit()
	assert_true(Game.save.secrets.has("test-lantern:sec_test"))
	await _level("test-lantern")
	assert_null(level.world.get_node_or_null("Objects/sec_test"), "not rebuilt")


func _melee() -> HitInfo:
	var i := HitInfo.new()
	i.team = "hero"
	i.source = "melee"
	i.damage = 0
	return i


func test_lantern_chest_is_hidden_and_flag_text() -> void:
	await _level("test-lantern")
	var c := level.world.get_node("Objects/lantern_chest") as Chest
	assert_true(c.hidden, "a lantern chest is hidden")
	level.set_flag("x_flag", "The old gate creaks open")
	assert_eq(level.hud.toast_text(), "The old gate creaks open", "per-flag toast text")
	level.set_flag("y_flag")
	assert_eq(level.hud.toast_text(), Level.DEFAULT_FLAG_TEXT)
