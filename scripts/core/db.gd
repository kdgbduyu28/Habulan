class_name Db
extends RefCounted
## Read-only game content from data/*.json, cached on first use. Every table is a
## Dictionary keyed by id.

const DATA := "res://data/"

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


static func item_bases() -> Dictionary:
	return _table("item_bases")


static func affixes() -> Dictionary:
	return _table("affixes")


## Misteryosong Tao's stock: every entry of data/shop.json.
static func shop_entries() -> Array:
	var v: Variant = _table("shop").get("entries", [])
	return v if v is Array else []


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


## Lobby world-map ids of a world in play order, boss last (e.g. ["1-1", ..., "1-B"]).
## Read from data/worlds.json; unrelated to the 3D levels.
static func world_node_ids(world_n: int) -> Array:
	var out: Array = []
	for st in world(world_n).get("stages", []):
		out.append(str(st.id))
	return out


static func hex_color(s: String, fallback := Color.WHITE) -> Color:
	return Color.from_string(s, fallback) if s != "" else fallback
