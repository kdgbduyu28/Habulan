extends Node
## Autoload "Game": the loaded save (settings live in save.settings), the selected hero / level
## and scene flow.

## A new key: the live v0.1.0 save and the alpha saves are ignored rather than read.
const SAVE_PATH := "user://habulan3.json"
const LEVEL := "res://scenes/level.tscn"
const MAIN := "res://scenes/main.tscn"
const LOBBY := "res://scenes/lobby3d.tscn"
## The in-game version label (Settings).
const VERSION := "1.10.1"

var save: SaveGame
## Hero played in the next level ("totoy", "nene", "teks").
var selected_hero: String = "totoy"
## Level id of the running / next level (data/levels/<id>.json).
var level_id: String = "dev-room"
var rng := RandomNumberGenerator.new()
## Set before go_lobby() (result Continue) so the lobby opens the world map, then clears it.
var reopen_map := false
## The last finish_level() summary, shown once by the lobby (then cleared).
var last_summary: Dictionary = {}
## True when `--level=` was on the command line (smoke runs and tests): main goes straight in
## instead of booting the lobby.
var level_from_cli := false
## True under GUT (any command-line arg naming gut: gut_cmdln.gd, the editor runner): tests
## get a fresh in-memory save, and
## persist() never touches the player's real save file.
var under_test := false
## `--test-save` after `--` (tools/smoke.sh): a fresh in-memory save that is never written,
## so a smoke run can't touch the player's save on any OS. Scenes still change normally.
var memory_save := false
## How many times persist() was asked to write (tests read it; counted under GUT too).
var persist_count := 0
## The six bosses in a row, while such a run lasts (SixNights); null otherwise.
var nights: SixNights = null
## A resume record handed to the next Level (Resume in the lobby); the Level takes it on load.
var pending_resume: Dictionary = {}
## Under GUT scene changes are recorded here instead of happening (the runner must survive).
var last_scene_request := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	for a in OS.get_cmdline_args():
		if a.to_lower().contains("gut"):
			under_test = true  # gut_cmdln.gd, or the editor's GUT runner scene
	memory_save = OS.get_cmdline_user_args().has("--test-save")
	save = SaveGame.new() if under_test or memory_save else SaveGame.load_from(SAVE_PATH)
	selected_hero = save.selected_hero
	QuestBook.refresh(save)
	_parse_cli()
	apply_settings()
	Bindings.apply(save.settings.get("bindings", {}))


## `--level=<id>` and `--hero=<id>` after `--` (so scenes/level.tscn launched directly honours them).
func _parse_cli() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			level_id = arg.trim_prefix("--level=")
			level_from_cli = true
		elif arg.begins_with("--hero="):
			selected_hero = arg.trim_prefix("--hero=")
		elif arg.begins_with("--set=") and memory_save:
			# Trying a setting out: --set=shadows:"off"
			var pair := arg.trim_prefix("--set=").split(":", true, 1)
			save.settings[pair[0]] = str_to_var(pair[1]) if pair.size() > 1 else true
	if memory_save and OS.get_cmdline_user_args().has("--no-talk"):
		save.seen[str(Db.level(level_id).get("intro_dialogue", ""))] = true


func apply_settings() -> void:
	Display.apply_settings(save.settings)
	Audio.apply_settings(save.settings)


# --- heroes --------------------------------------------------------------------------

## Makes `id` the selected hero (lobby, level panel) and remembers it in the save.
func select_hero(id: String) -> void:
	if not Db.HERO_IDS.has(id):
		return
	selected_hero = id
	if save != null and save.selected_hero != id:
		save.selected_hero = id
		persist()


## What `hero_id` brings into a level from the save: level, upgrades, charms, difficulty.
func profile_loadout(hero_id: String) -> Loadout:
	return Loadout.build(save, hero_id) if save != null else Loadout.default(hero_id)


# --- levels --------------------------------------------------------------------------

## The level panel's PLAY: `hero_id` becomes the selection (persisted), then the level starts;
## Level spawns the hero with profile_loadout(hero_id).
func play(id: String, hero_id: String) -> void:
	nights = null
	select_hero(hero_id)
	start_level(id)


## Starts the six nights with `hero_id`: the first boss, full hearts, the clock at zero.
func play_nights(hero_id: String, long := false) -> void:
	select_hero(hero_id)
	nights = SixNights.make(hero_id, long)
	start_level(nights.level_id())


## The practice yard with `hero_id`: nothing there counts, and a run waiting to be resumed stays.
func play_yard(hero_id: String) -> void:
	nights = null
	select_hero(hero_id)
	start_level(PracticeYard.LEVEL)


## Opens a 3D level by id (data/levels/<id>.json) with `selected_hero`.
func start_level(id: String) -> void:
	level_id = id
	_change_scene(LEVEL)


## The end of a level run (clear panel Continue, pause Quit to lobby): applies the result
## to the save, clears the resume record, persists, then goes to the lobby, which shows the
## summary (LevelResult.apply) once as a toast and reopens the map.
func finish_level(r: LevelResult) -> Dictionary:
	var summary := apply_result(r)
	leave_to_lobby(summary)
	return summary


## Back to the lobby after a run already applied: it shows `summary` once and reopens the map.
func leave_to_lobby(summary: Dictionary) -> void:
	last_summary = summary
	reopen_map = true
	go_lobby()


## Applies a finished run (clear or quit) to the save without leaving the scene: finds, XP,
## quest steps; clears the resume record and persists. Replay / restart use it directly.
func apply_result(r: LevelResult) -> Dictionary:
	var summary := {}
	if r != null and save != null:
		summary = r.apply(save)
		summary["quests_done"] = QuestBook.record(save, r)
		save.resume = {}
		persist()
	return summary


## One line for the lobby toast. After a clear the level-end screen has already shown the
## finds and the XP, so only what is left to do in the camp is said; a quit lists what was kept.
func summary_text(summary: Dictionary) -> String:
	if summary.is_empty():
		return ""
	var claim := ""
	for id in summary.get("quests_done", []):
		if not QuestBook.is_npc_quest(str(id)):
			claim = "Quest complete! Claim it from Ermitanyo"
	if str(summary.get("outcome", "")) == "clear":
		return claim
	var parts: PackedStringArray = ["Progress kept"]
	parts.append("+%d XP" % int(summary.get("xp", 0)))
	if int(summary.get("gold", 0)) > 0:
		parts.append("+%d gold" % int(summary.get("gold", 0)))
	var mats: Variant = summary.get("mats", {})
	if mats is Dictionary:
		for m in mats:
			if int(mats[m]) > 0:
				parts.append("+%d %s" % [int(mats[m]), str(m).replace("_", " ")])
	if int(summary.get("levels_gained", 0)) > 0:
		parts.append("Level up!")
	if claim != "":
		parts.append(claim)
	return "  ".join(parts)


## Back to the campfire lobby (scenes/lobby3d.tscn).
func go_lobby() -> void:
	nights = null
	_change_scene(LOBBY)


## Unpauses and changes scene. Under GUT it only records `last_scene_request`, so a test can
## press PLAY or Quit without replacing the test runner.
func _change_scene(path: String) -> void:
	last_scene_request = path
	if under_test:
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


# --- checkpoint resume --------------------------------------------------------------------

## The Level's autosave at a checkpoint (and when the app goes to the background):
## {level_id, hero_id, checkpoint_id, quarters, result}. Persisted at once.
func write_resume(rec: Dictionary) -> void:
	if save == null:
		return
	save.resume = rec.duplicate(true)
	persist()


## A resume record whose level can still be played (the lobby offers it on launch).
func has_resume() -> bool:
	if save == null or save.resume.is_empty():
		return false
	var id := str(save.resume.get("level_id", ""))
	return Campaign.is_playable(id) and Db.HERO_IDS.has(str(save.resume.get("hero_id", "")))


## The level name the resume prompt shows.
func resume_level_name() -> String:
	if save == null:
		return ""
	var id := str(save.resume.get("level_id", ""))
	return str(Campaign.card(save, id).name)


## Resume: the record's level with its hero; the Level puts the hero back at the checkpoint
## with the saved hearts and the run's finds.
func resume_level() -> void:
	if not has_resume():
		return
	nights = null
	pending_resume = save.resume.duplicate(true)
	select_hero(str(pending_resume.get("hero_id", "totoy")))
	start_level(str(pending_resume.get("level_id", "")))


## Discard: the record is cleared and persisted.
func discard_resume() -> void:
	pending_resume = {}
	if save != null:
		save.resume = {}
	persist()


# --- saving --------------------------------------------------------------------------

func persist() -> void:
	persist_count += 1
	if save == null or under_test or memory_save:
		return
	var err := save.save_to(SAVE_PATH)
	if err != OK:
		push_warning("Game: save failed (%s)" % error_string(err))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			persist()
