extends Node
## Autoload "Game": the loaded save, the run in progress, and scene flow.

signal gold_changed(gold: int)
signal potions_changed(potions: int, slots: int)
signal run_ended(result: Dictionary)
signal hero_changed(class_id: String)

const SAVE_PATH := "user://save.json"
const OVERWORLD := "res://scenes/overworld.tscn"
const DUNGEON := "res://scenes/dungeon.tscn"
const TITLE := "res://scenes/title.tscn"

var save: SaveGame
var run: RunLedger
var last_result := {}   # the latest settled run, shown once by the overworld
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	load_save()


func load_save() -> void:
	save = SaveGame.load_from(SAVE_PATH)
	if not save.last_result.is_empty():
		last_result = save.last_result
		save.last_result = {}
		persist()
	_apply_settings()


func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func new_game() -> void:
	save = SaveGame.new()
	run = null
	last_result = {}
	persist()
	_apply_settings()


func _apply_settings() -> void:
	var q: String = save.settings.get("quality", "")
	Display.apply_profile(q if q != "" else Display.default_profile())
	Audio.apply_settings(save.settings)


func hero() -> HeroState:
	return save.active()


func set_active_hero(class_id: String) -> void:
	if class_id in Roster.CLASS_IDS and class_id != save.active_hero:
		save.active_hero = class_id
		persist()
		hero_changed.emit(class_id)


func stats(class_id: String = "") -> StatBlock:
	var h := save.roster.hero(class_id if class_id != "" else save.active_hero)
	return HeroStats.compute(h, save.stash)


func legendaries(class_id: String = "") -> Array:
	var h := save.roster.hero(class_id if class_id != "" else save.active_hero)
	return HeroStats.legendaries(h, save.stash)


# --- runs ----------------------------------------------------------------------------

func begin_run(dungeon_id: String, class_id: String) -> void:
	set_active_hero(class_id)
	run = RunLedger.new(class_id, dungeon_id)
	save.active_run = run.to_dict()
	persist()
	get_tree().change_scene_to_file(DUNGEON)


func in_run() -> bool:
	return run != null and not run.resolved


func end_run(outcome: String) -> Dictionary:
	if run == null:
		return {}
	var result := run.resolve(outcome, save)
	if result.is_empty():
		return {}
	run = null
	last_result = result
	persist()
	gold_changed.emit(save.gold)
	run_ended.emit(result)
	return result


func current_dungeon() -> Dictionary:
	return Db.dungeon(run.dungeon_id) if run != null else {}


func add_run_gold(amount: int) -> void:
	if in_run():
		run.gold += amount
		gold_changed.emit(save.gold + run.gold)
	else:
		save.gold += amount
		gold_changed.emit(save.gold)


func add_run_xp(amount: int) -> void:
	if in_run():
		run.xp += amount
	else:
		var h := hero()
		var v := XpCurve.add(h.level, h.xp, amount)
		h.level = v.x
		h.xp = v.y


func mark_met(enemy_id: String) -> void:
	save.bestiary[enemy_id] = true


func use_potion() -> bool:
	if save.potions <= 0:
		return false
	save.potions -= 1
	potions_changed.emit(save.potions, save.potion_slots)
	return true


func add_potion() -> bool:
	if save.potions >= save.potion_slots:
		return false
	save.potions += 1
	potions_changed.emit(save.potions, save.potion_slots)
	return true


func refill_potions() -> void:
	save.potions = save.potion_slots
	potions_changed.emit(save.potions, save.potion_slots)
	persist()


# --- saving --------------------------------------------------------------------------

func persist() -> void:
	if save == null:
		return
	if in_run():
		save.active_run = run.to_dict()
	var err := save.save_to(SAVE_PATH)
	if err != OK:
		push_warning("Game: save failed (%s)" % error_string(err))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			persist()


# --- scenes --------------------------------------------------------------------------

func go_overworld() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(OVERWORLD)


func go_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE)
