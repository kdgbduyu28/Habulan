extends Node
## Autoload "Game": the loaded save, the selected hero / level, settings and scene flow.

## A new key: the live v0.1.0 save and the alpha saves are ignored rather than read.
const SAVE_PATH := "user://habulan3.json"
const LEVEL := "res://scenes/level.tscn"
const MAIN := "res://scenes/main.tscn"

var save: SaveGame
## Hero played in the next level ("totoy", "nene", "teks").
var selected_hero: String = "totoy"
## Level id of the running / next level (data/levels/<id>.json).
var level_id: String = "dev-room"
## In-memory play settings (Plan 3 moves them into the save).
var settings: Dictionary = {"cam_sens": 1.0, "cam_invert_y": false, "touch_auto_lock": true, "shake": true}
var rng := RandomNumberGenerator.new()
## Set before go_lobby() (result Continue) so the lobby opens the world map, then clears it.
var reopen_map := false
## The last finish_level() summary, shown once by the lobby (then cleared).
var last_summary: Dictionary = {}
## True when `--level=` was on the command line (smoke runs and tests): main skips the picker.
var level_from_cli := false
## Set by go_picker(): main shows the dev picker even after a CLI level.
var want_picker := false
## True under GUT (any command-line arg naming gut: gut_cmdln.gd, the editor runner): tests
## get a fresh in-memory save, and
## persist() never touches the player's real save file.
var under_test := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	for a in OS.get_cmdline_args():
		if a.to_lower().contains("gut"):
			under_test = true  # gut_cmdln.gd, or the editor's GUT runner scene
	save = SaveGame.new() if under_test else SaveGame.load_from(SAVE_PATH)
	selected_hero = save.selected_hero
	QuestBook.refresh(save)
	_parse_cli()
	apply_settings()


## `--level=<id>` and `--hero=<id>` after `--` (so scenes/level.tscn launched directly honours them).
func _parse_cli() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			level_id = arg.trim_prefix("--level=")
			level_from_cli = true
		elif arg.begins_with("--hero="):
			selected_hero = arg.trim_prefix("--hero=")


func apply_settings() -> void:
	var q: String = str(save.settings.get("quality", ""))
	Display.apply_profile(q if q != "" else Display.default_profile())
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

## Opens a 3D level by id (data/levels/<id>.json) with `selected_hero`.
func start_level(id: String) -> void:
	level_id = id
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL)


## The end of a level run (clear panel Continue, pause Quit to lobby): applies the result
## to the save, clears the resume record, persists, then goes to the lobby, which shows the
## summary ({xp, levels_gained, first_clear, gold, mats}) once as a toast.
func finish_level(r: LevelResult) -> Dictionary:
	var summary := apply_result(r)
	last_summary = summary
	go_lobby()
	return summary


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


## One line for the lobby toast, e.g. "Level clear  +50 XP  +34 gold  Level up!".
func summary_text(summary: Dictionary) -> String:
	if summary.is_empty():
		return ""
	var parts: PackedStringArray = []
	parts.append("Level clear" if str(summary.get("outcome", "")) == "clear" else "Progress kept")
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
	var done: Variant = summary.get("quests_done", [])
	if done is Array and not (done as Array).is_empty():
		parts.append("Quest complete!")
	return "  ".join(parts)


## Back to the dev picker (pause menu), until Plan 3's lobby replaces it.
func go_picker() -> void:
	want_picker = true
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN)


## Back to the lobby. Until the 3D lobby exists (Plan 3 Task 7) this is the dev picker.
func go_lobby() -> void:
	want_picker = true
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN)


# --- saving --------------------------------------------------------------------------

func persist() -> void:
	if save == null or under_test:
		return
	var err := save.save_to(SAVE_PATH)
	if err != OK:
		push_warning("Game: save failed (%s)" % error_string(err))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			persist()
