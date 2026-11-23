class_name SaveGame
extends RefCounted
## Everything persisted to user://save.json. Versioned; a save older than v2 (the old
## ARPG) starts a fresh game.

const VERSION := 2

var roster := Roster.new()
var stash := Stash.new()
var coins := 0
var crystals := 0
var active_hero := "nene"
var progress := Progress.new()
var quests := {}       # quest id -> progress/claimed state
var stage_stats := {}  # stage id -> best run numbers
var bestiary := {}     # enemy id -> true once met
var settings := {"music": true, "sfx": true, "quality": ""}
var seen := {}         # dialogue id -> true


func to_dict() -> Dictionary:
	return {
		"version": VERSION, "roster": roster.to_dict(), "stash": stash.to_dict(),
		"coins": coins, "crystals": crystals, "active_hero": active_hero,
		"progress": progress.to_dict(), "quests": quests.duplicate(true),
		"stage_stats": stage_stats.duplicate(true), "bestiary": bestiary.duplicate(),
		"settings": settings.duplicate(), "seen": seen.duplicate(),
	}


static func from_dict(d: Dictionary) -> SaveGame:
	var s := SaveGame.new()
	if int(d.get("version", 0)) < VERSION:
		return s
	s.roster = Roster.from_dict(_dict(d, "roster"))
	s.stash = Stash.from_dict(_dict(d, "stash"))
	s.roster.drop_missing(s.stash)
	s.coins = maxi(0, int(d.get("coins", 0)))
	s.crystals = maxi(0, int(d.get("crystals", 0)))
	s.active_hero = str(d.get("active_hero", "nene"))
	if not s.active_hero in Roster.HERO_IDS:
		s.active_hero = "nene"
	s.progress = Progress.from_dict(_dict(d, "progress"))
	s.quests = _dict(d, "quests").duplicate(true)
	s.stage_stats = _dict(d, "stage_stats").duplicate(true)
	s.bestiary = _dict(d, "bestiary").duplicate()
	var st := _dict(d, "settings")
	for k in s.settings:
		if st.has(k):
			s.settings[k] = st[k]
	s.seen = _dict(d, "seen").duplicate()
	return s


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return v if v is Dictionary else {}


## Missing -> new game. Unreadable -> copy it to <path>.bak and start new.
static func load_from(path: String) -> SaveGame:
	if not FileAccess.file_exists(path):
		return SaveGame.new()
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var ok := json.parse(text) == OK
	var parsed: Variant = json.data if ok else null
	if not parsed is Dictionary:
		var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if bak != null:
			bak.store_string(text)
			bak.close()
		push_warning("SaveGame: %s was unreadable; backed up to .bak and started fresh" % path)
		return SaveGame.new()
	return SaveGame.from_dict(parsed)


func save_to(path: String) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


func active() -> HeroState:
	return roster.hero(active_hero)
