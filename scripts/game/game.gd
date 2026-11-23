extends Node
## Autoload "Game": the loaded save, the stage run in progress, and scene flow.

const SAVE_PATH := "user://save.json"
const LOBBY := "res://scenes/lobby.tscn"
const STAGE := "res://scenes/stage.tscn"

var save: SaveGame
var run: RunState   # null outside a stage
var rng := RandomNumberGenerator.new()
## Set before go_lobby() (result Continue) so the lobby opens the world map, then clears it.
var reopen_map := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	save = SaveGame.load_from(SAVE_PATH)
	apply_settings()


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


# --- stage runs ----------------------------------------------------------------------

## Opens a stage. A locked stage is refused unless `force` (dev / smoke runs).
func start_stage(stage_id: String, force := false) -> void:
	if Db.stage(stage_id).is_empty():
		push_warning("Game: unknown stage '%s'" % stage_id)
		return
	if not force and not save.progress.is_unlocked(stage_id):
		push_warning("Game: stage '%s' is locked" % stage_id)
		return
	make_run(stage_id)
	get_tree().paused = false
	get_tree().change_scene_to_file(STAGE)


## Creates the RunState for a stage with the active hero (no scene change).
func make_run(stage_id: String) -> RunState:
	run = RunState.new(stage_id, save.active_hero)
	return run


## Settles the current run into the save, persists and clears the run.
## outcome is "clear", "quit" or "fail". Returns StageResult.settle's dictionary.
func finish_stage(outcome: String) -> Dictionary:
	if run == null:
		return {}
	var result := StageResult.settle(save, run, outcome, rng)
	run = null
	persist()
	return result


## Pays for a continue (run coins first, then the wallet). False when it can't be afforded.
func pay_continue() -> bool:
	if run == null or not run.can_continue(save.coins):
		return false
	var owed := run.pay_continue(save.coins)
	save.coins = maxi(save.coins - owed, 0)
	persist()
	return true


func go_lobby() -> void:
	run = null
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
