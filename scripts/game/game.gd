extends Node
## Autoload "Game": the loaded save, the selected hero / level, settings and scene flow.

const SAVE_PATH := "user://save.json"
const LOBBY := "res://scenes/lobby.tscn"
const LEVEL := "res://scenes/level.tscn"
const MAIN := "res://scenes/main.tscn"
const DEV_LEVELS: PackedStringArray = ["dev-room", "dev-puzzles", "dev-enemies"]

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
## True when `--level=` was on the command line (smoke runs and tests): main skips the picker.
var level_from_cli := false
## Set by go_picker(): main shows the dev picker even after a CLI level.
var want_picker := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	_parse_cli()
	save = SaveGame.load_from(SAVE_PATH)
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

func set_active_hero(id: String) -> void:
	if id in Roster.HERO_IDS and id != save.active_hero:
		save.active_hero = id
		persist()


func stats(hero_id := "") -> StatBlock:
	var h := save.roster.hero(hero_id if hero_id != "" else save.active_hero)
	return HeroStats.compute(h, save.stash)


# --- levels --------------------------------------------------------------------------

## Opens a 3D level by id (data/levels/<id>.json) with `selected_hero`.
func start_level(id: String) -> void:
	level_id = id
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL)


## Back to the dev picker (pause menu), until Plan 3's lobby replaces it.
func go_picker() -> void:
	want_picker = true
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN)


func go_lobby() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(LOBBY)


# --- saving --------------------------------------------------------------------------

func persist() -> void:
	if save == null:
		return
	var err := save.save_to(SAVE_PATH)
	if err != OK:
		push_warning("Game: save failed (%s)" % error_string(err))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			persist()
