class_name Db
extends RefCounted
## Read-only game content from data/*.json, cached on first use. Every table is a
## Dictionary keyed by id.

const DATA := "res://data/"
## The three playable heroes, in lobby / picker order.
const HERO_IDS: PackedStringArray = ["totoy", "nene", "teks"]
## Dev rooms: playable, they record stats, and never count as World 1 progress.
const DEV_LEVELS: PackedStringArray = ["dev-room", "dev-puzzles", "dev-enemies"]

static var _cache: Dictionary = {}


static func load_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Db: cannot read %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("Db: invalid JSON in %s" % path)
		return {}
	return parsed


static func _table(name: String) -> Dictionary:
	if not _cache.has(name):
		_cache[name] = load_json(DATA + name + ".json")
	return _cache[name]


static func heroes() -> Dictionary:
	return _table("heroes")


static func worlds() -> Dictionary:
	return _table("worlds")


static func enemies() -> Dictionary:
	return _table("enemies")


static func quests() -> Dictionary:
	return _table("quests")


## Ermitanyo's lines: id -> [{speaker, text}, ...].
static func dialogue() -> Dictionary:
	return _table("dialogue")


static func enemy(id: String) -> Dictionary:
	return enemies().get(id, {})


## A hero's definition: {name, color, damage_taken_mult, speed_walk, speed_run, kit}.
static func hero_def(id: String) -> Dictionary:
	var d: Variant = heroes().get(id, {})
	return d if d is Dictionary else {}


static func world(n: int) -> Dictionary:
	return worlds().get(str(n), {})


## A level's layout, from data/levels/<id>.json. {} if missing. Cached.
static func level(id: String) -> Dictionary:
	var key := "levels/" + id
	if not _cache.has(key):
		var path := DATA + key + ".json"
		if not FileAccess.file_exists(path):
			return {}
		_cache[key] = load_json(path)
	return _cache[key]


## True when data/levels/<id>.json exists (a level card is playable).
static func level_exists(id: String) -> bool:
	return id != "" and FileAccess.file_exists(DATA + "levels/" + id + ".json")


static func hex_color(s: String, fallback := Color.WHITE) -> Color:
	return Color.from_string(s, fallback) if s != "" else fallback
