class_name Db
extends RefCounted
## Read-only game content from data/*.json, cached on first use. Every table is a
## Dictionary keyed by id.

const DATA := "res://data/"
## The three playable heroes, in lobby order.
const HERO_IDS: PackedStringArray = ["totoy", "nene", "teks"]
## Dev rooms: playable, they record stats, and never count as World 1 progress.
const DEV_LEVELS: PackedStringArray = ["dev-room", "dev-puzzles", "dev-enemies"]

## Worlds built as packs: data/w<N>/<table>.json is merged into each table.
const PACKS: Array = [3, 4, 5, 6]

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
		var table: Dictionary = load_json(DATA + name + ".json")
		for w in PACKS:  # each world pack's own data on top
			var path := "%sw%d/%s.json" % [DATA, w, name]
			if FileAccess.file_exists(path):
				table.merge(load_json(path) as Dictionary, true)
		_cache[name] = table
	return _cache[name]


## A table stored as a JSON list (data/upgrades.json). [] when missing or not a list.
static func _list(name: String) -> Array:
	if not _cache.has(name):
		var list: Variant = load_json(DATA + name + ".json")
		for w in PACKS:
			var path := "%sw%d/%s.json" % [DATA, w, name]
			if list is Array and FileAccess.file_exists(path):
				(list as Array).append_array(load_json(path) as Array)
		_cache[name] = list
	var v: Variant = _cache[name]
	return v if v is Array else []


## Misteryosong Tao's fixed upgrades, in shop order: [{id, hero, name, text, cost, world, effect}].
static func upgrades() -> Array:
	return _list("upgrades")


static func upgrade(id: String) -> Dictionary:
	for e in upgrades():
		if e is Dictionary and str((e as Dictionary).get("id", "")) == id:
			return e
	return {}


## The skill tree: hero -> its three branches (see Skills).
static func skills() -> Dictionary:
	return _table("skills")


## Charms sold by Tao, equipped per hero: id -> {name, text, cost, world, effect}.
static func charms() -> Dictionary:
	return _table("charms")


## Quick-slot consumables: id -> {name, text, cost, effect, hidden?}.
static func consumables() -> Dictionary:
	return _table("consumables")


static func heroes() -> Dictionary:
	return _table("heroes")


static func worlds() -> Dictionary:
	return _table("worlds")


static func enemies() -> Dictionary:
	return _table("enemies")


static func quests() -> Dictionary:
	return _table("quests")


## Folklore pages picked up in levels: id -> {id, title, text}.
static func folklore() -> Dictionary:
	return _table("folklore")


## Ermitanyo's lines: id -> [{speaker, text}, ...].
static func dialogue() -> Dictionary:
	return _table("dialogue")


## Character looks (data/looks.json): id -> {model, hide: [mesh names], tint: {mesh name: hex},
## idle?}. `model` is a file stem in assets/models/kaykit/adventurers/.
static func looks() -> Dictionary:
	return _table("looks")


## One look, or {} when unknown.
static func look(id: String) -> Dictionary:
	var d: Variant = looks().get(id, {})
	return d if d is Dictionary else {}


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
