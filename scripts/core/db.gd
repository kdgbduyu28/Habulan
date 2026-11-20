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


static func classes() -> Dictionary:
	return _table("classes")


static func skills() -> Dictionary:
	return _table("skills")


static func enemies() -> Dictionary:
	return _table("enemies")


static func dungeons() -> Dictionary:
	return _table("dungeons")


static func item_bases() -> Dictionary:
	return _table("item_bases")


static func affixes() -> Dictionary:
	return _table("affixes")


static func legendaries() -> Dictionary:
	return _table("legendaries")


static func npcs() -> Dictionary:
	return _table("npcs")


static func story(class_id: String) -> Dictionary:
	return _table("story/" + class_id)


static func dungeon(id: String) -> Dictionary:
	return dungeons().get(id, {})


static func enemy(id: String) -> Dictionary:
	return enemies().get(id, {})


static func class_def(id: String) -> Dictionary:
	return classes().get(id, {})


static func skill(id: String) -> Dictionary:
	return skills().get(id, {})


## Dungeon ids in overworld order (by recommended level).
static func dungeon_ids() -> Array:
	var ids := dungeons().keys()
	ids.sort_custom(func(a, b): return dungeons()[a].recommended_level < dungeons()[b].recommended_level)
	return ids


## Every enemy id a dungeon can spawn (waves, side rooms, boss), in first-seen order.
static func dungeon_enemy_ids(id: String) -> Array:
	var d := dungeon(id)
	var out: Array = []
	for room in d.get("rooms", []):
		for wave in room.get("waves", []):
			for entry in wave:
				if not out.has(entry.enemy):
					out.append(entry.enemy)
	for e in d.get("enemies_preview", []):
		if not out.has(e):
			out.append(e)
	return out


static func hex_color(s: String, fallback := Color.WHITE) -> Color:
	return Color.from_string(s, fallback) if s != "" else fallback
