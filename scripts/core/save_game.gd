class_name SaveGame
extends RefCounted
## Everything persisted to user://save.json. Versioned; older saves are migrated.

const VERSION := 1

var roster := Roster.new()
var stash := Stash.new()
var gold := 0
var potion_slots := 3
var potions := 3
var bestiary := {}      # enemy id -> true once met
var bosses_beaten := {} # boss id -> true
var settings := {"music": true, "sfx": true, "quality": ""}
var active_hero := "barbarian"
var last_entrance := ""
var active_run := {}    # a RunLedger dict while inside a dungeon, else {}
var last_result := {}   # set when an interrupted run is settled at load


func to_dict() -> Dictionary:
	return {
		"version": VERSION, "roster": roster.to_dict(), "stash": stash.to_dict(), "gold": gold,
		"potion_slots": potion_slots, "potions": potions, "bestiary": bestiary.duplicate(),
		"bosses_beaten": bosses_beaten.duplicate(), "settings": settings.duplicate(),
		"active_hero": active_hero, "last_entrance": last_entrance,
		"active_run": active_run.duplicate(true),
	}


static func from_dict(d: Dictionary) -> SaveGame:
	d = _migrate(d)
	var s := SaveGame.new()
	s.roster = Roster.from_dict(d.get("roster", {}))
	s.stash = Stash.from_dict(d.get("stash", {}))
	s.roster.drop_missing(s.stash)
	s.gold = maxi(0, int(d.get("gold", 0)))
	s.potion_slots = clampi(int(d.get("potion_slots", 3)), 3, Shop.MAX_POTION_SLOTS)
	s.potions = clampi(int(d.get("potions", s.potion_slots)), 0, s.potion_slots)
	s.bestiary = d.get("bestiary", {}).duplicate()
	s.bosses_beaten = d.get("bosses_beaten", {}).duplicate()
	var st: Dictionary = d.get("settings", {})
	for k in s.settings:
		if st.has(k):
			s.settings[k] = st[k]
	s.active_hero = str(d.get("active_hero", "barbarian"))
	if not s.active_hero in Roster.CLASS_IDS:
		s.active_hero = "barbarian"
	s.last_entrance = str(d.get("last_entrance", ""))
	s.active_run = d.get("active_run", {}).duplicate(true)
	return s


## v0 (pre-release) kept heroes at the top level and had no version key.
static func _migrate(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	var v := int(out.get("version", 0))
	if v < 1:
		if out.has("heroes") and not out.has("roster"):
			out["roster"] = out["heroes"]
			out.erase("heroes")
		out["version"] = 1
	return out


## Missing -> new game. Unreadable -> copy it to <path>.bak and start new.
## An interrupted run (app closed mid-dungeon) is settled as a retreat.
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
	var s := SaveGame.from_dict(parsed)
	if not s.active_run.is_empty():
		var run := RunLedger.from_dict(s.active_run)
		s.last_result = run.resolve("retreat", s)
		s.active_run = {}
	return s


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
