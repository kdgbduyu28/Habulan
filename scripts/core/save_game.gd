class_name SaveGame
extends RefCounted
## Everything persisted to Game.SAVE_PATH (user://habulan3.json). Versioned: a save older than
## v3 starts a new game. Unknown top-level keys (from a newer build) are kept in `_extra_keys`
## and written back, so they are never lost.

const VERSION := 3
const SETTINGS_DEFAULTS := {
	"music": true, "sfx": true, "cam_sens": 1.0, "cam_invert_y": false, "shake": true,
	"cam_distance": 1.0, "cam_recenter": true,
	"vibration": true, "damage_numbers": true, "subtitle_size": "normal",
	"touch_auto_lock": true, "aim_assist": true, "auto_scale": true, "steady_pace": true, "difficulty": "normal", "quality": "",
	"enemy_bars": "combat", "low_health_pulse": true, "control_tips": true,
	"music_vol": 1.0, "sfx_vol": 1.0,
	"shadows": "auto", "render_scale": 1.0, "antialias": "auto", "fps_limit": "off",
	"show_fps": false, "fullscreen": false,
	"bindings": {},
}
const KNOWN_KEYS: PackedStringArray = [
	"version", "profile", "wallet", "upgrades", "charms", "consumables", "quick",
	"selected_hero", "cleared", "extras", "secrets", "quests", "level_stats", "bestiary",
	"folklore", "seen", "settings", "resume", "opened", "flags", "skills",
]

var profile := Profile.new()
var wallet := Wallet.new()
## Upgrade id -> true once bought.
var upgrades := {}
## Hero -> {skill id: true} (Skills).
var skills := {}
## {"owned": {id: true}, "equipped": {hero: [ids]}}.
var charms := {"owned": {}, "equipped": {}}
## Consumable id -> count carried.
var consumables := {}
## Hero -> [consumable ids], one per quick slot.
var quick := {}
var selected_hero := "totoy"
## Level id -> true once cleared (never the dev rooms).
var cleared := {}
## "<level>:<marker>" -> true for each hero extra / secret found.
var extras := {}
var secrets := {}
## "<level>/<marker>" -> true for one-time markers already used up: opened chests, taken heart
## containers and folklore pages. Their levels build them open / leave them out (any level,
## dev rooms included). See Campaign.is_taken.
var opened := {}
## Quest id -> {accepted, progress, done, claimed}.
var quests := {}
## Level id -> playtest numbers (attempts, clears, best_time, deaths, heroes, ...).
var level_stats := {}
## Enemy kind -> kills.
var bestiary := {}
## Folklore page id -> true.
var folklore := {}
## Dialogue id -> true once played.
var seen := {}
## World flags set by switches (`sets_flag`), e.g. "shortcut_1_4" -> true; gates with `flag`
## open at load when theirs is set.
var flags := {}
var settings := SETTINGS_DEFAULTS.duplicate(true)
## Mid-level checkpoint record ({} means none): {level_id, hero_id, checkpoint_id, quarters, result}.
var resume := {}
## Top-level keys this build doesn't know, written back unchanged.
var _extra_keys := {}


func to_dict() -> Dictionary:
	var d := _extra_keys.duplicate(true)
	d.merge({
		"version": VERSION, "profile": profile.to_dict(), "wallet": wallet.to_dict(),
		"upgrades": upgrades.duplicate(true), "charms": charms.duplicate(true),
		"consumables": consumables.duplicate(true), "quick": quick.duplicate(true),
		"selected_hero": selected_hero, "cleared": cleared.duplicate(true),
		"extras": extras.duplicate(true), "secrets": secrets.duplicate(true),
		"quests": quests.duplicate(true), "level_stats": level_stats.duplicate(true),
		"bestiary": bestiary.duplicate(true), "folklore": folklore.duplicate(true),
		"seen": seen.duplicate(true), "settings": settings.duplicate(true),
		"opened": opened.duplicate(true), "skills": skills.duplicate(true), "flags": flags.duplicate(true),
		"resume": resume.duplicate(true),
	}, true)
	return d


## An older version starts new. The same or a newer one loads what this build knows and keeps
## the rest in `_extra_keys`.
static func from_dict(d: Dictionary) -> SaveGame:
	var s := SaveGame.new()
	if int(d.get("version", 0)) < VERSION:
		return s
	s.profile = Profile.from_dict(_dict(d, "profile"))
	s.wallet = Wallet.from_dict(_dict(d, "wallet"))
	s.upgrades = _flags(_dict(d, "upgrades"))
	var sk := _dict(d, "skills")
	for hero in sk:
		s.skills[str(hero)] = _flags(_dict(sk, str(hero)))
	var ch := _dict(d, "charms")
	s.charms = {"owned": _flags(_dict(ch, "owned")), "equipped": {}}
	var eq := _dict(ch, "equipped")
	for hero in eq:
		s.charms.equipped[str(hero)] = _str_list(eq[hero])
	var cons := _dict(d, "consumables")
	for id in cons:
		var n := int(cons[id])
		if n > 0:
			s.consumables[str(id)] = n
	var q := _dict(d, "quick")
	for hero in q:
		s.quick[str(hero)] = _str_list(q[hero])
	s.selected_hero = str(d.get("selected_hero", "totoy"))
	if not Db.HERO_IDS.has(s.selected_hero):
		s.selected_hero = "totoy"
	s.cleared = _flags(_dict(d, "cleared"))
	s.extras = _flags(_dict(d, "extras"))
	s.secrets = _flags(_dict(d, "secrets"))
	s.quests = _dict(d, "quests").duplicate(true)
	s.level_stats = _dict(d, "level_stats").duplicate(true)
	var b := _dict(d, "bestiary")
	for k in b:
		s.bestiary[str(k)] = maxi(0, int(b[k]))
	s.folklore = _flags(_dict(d, "folklore"))
	s.opened = _flags(_dict(d, "opened"))
	s.seen = _flags(_dict(d, "seen"))
	s.flags = _flags(_dict(d, "flags"))
	var st := _dict(d, "settings")
	for k in st:
		# Known keys keep their type (a bad value keeps the default); unknown ones are kept.
		if not SETTINGS_DEFAULTS.has(k) or _same_kind(st[k], SETTINGS_DEFAULTS[k]):
			s.settings[k] = st[k]
	s.resume = _dict(d, "resume").duplicate(true)
	for k in d:
		if not KNOWN_KEYS.has(str(k)):
			s._extra_keys[k] = d[k]
	return s


## One setting of the running game (Game.save.settings), else SETTINGS_DEFAULTS, else
## `fallback`. Static so level code reads settings without holding the autoload.
static func setting(key: String, fallback: Variant = null) -> Variant:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var g: Node = (loop as SceneTree).root.get_node_or_null("Game")
		if g != null:
			var s: Variant = g.get("save")
			if s is SaveGame and (s as SaveGame).settings.has(key):
				return (s as SaveGame).settings[key]
	return SETTINGS_DEFAULTS.get(key, fallback)


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return v if v is Dictionary else {}


## id -> true for every truthy entry.
static func _flags(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		if bool(d[k]):
			out[str(k)] = true
	return out


static func _str_list(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x in (v as Array):
			out.append(str(x))
	return out


## Numbers count as one kind (JSON turns every number into a float).
static func _same_kind(a: Variant, b: Variant) -> bool:
	var na := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
	var nb := typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
	if na or nb:
		return na and nb
	return typeof(a) == typeof(b)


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
