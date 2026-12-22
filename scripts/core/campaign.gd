class_name Campaign
extends RefCounted
## World map rules over data/worlds.json: which levels are unlocked and playable, the level
## cards, their hero-extra slots, and the dev rooms. Pure and static.
##
## Unlocking: 1-1 is always open; every other level needs the one before it cleared (so 1-B needs
## 1-D, and 2-1 needs 1-B). A level without data/levels/<id>.json is "Coming soon".
## The dev rooms are always open and playable and never count as World 1 progress.

const WORLDS := 6


## A world's levels in play order: [{id, name, recommended, kind}]. [] for a world without any.
static func levels(world: int) -> Array:
	var v: Variant = Db.world(world).get("levels", [])
	return v if v is Array else []


static func world_open(world: int) -> bool:
	return bool(Db.world(world).get("open", false))


## {world, index, def} of a campaign level id, or {} (dev rooms and unknown ids).
static func find(id: String) -> Dictionary:
	for w in range(1, WORLDS + 1):
		var list := levels(w)
		for i in list.size():
			var d: Variant = list[i]
			if d is Dictionary and str((d as Dictionary).get("id", "")) == id:
				return {"world": w, "index": i, "def": d}
	return {}


static func is_dev_room(id: String) -> bool:
	return Db.DEV_LEVELS.has(id)


static func is_unlocked(save: SaveGame, id: String) -> bool:
	if is_dev_room(id):
		return true
	var f := find(id)
	if f.is_empty() or not world_open(int(f.world)):
		return false
	var i := int(f.index)
	if i == 0:
		return int(f.world) == 1 or _world_cleared(save, int(f.world) - 1)
	var prev: Dictionary = levels(int(f.world))[i - 1]
	return save.cleared.has(str(prev.get("id", "")))


## World `w`'s last level (its boss) is cleared.
static func _world_cleared(save: SaveGame, w: int) -> bool:
	var list := levels(w)
	return not list.is_empty() and save.cleared.has(str((list.back() as Dictionary).get("id", "")))


## The layout file exists.
static func is_playable(id: String) -> bool:
	return Db.level_exists(id)


## Hero -> [{id, found}] from the layout's `extra` markers (every hero listed, maybe empty).
## Empty when there is no layout. `found` reads `save` when one is given.
static func extras_slots(id: String, save: SaveGame = null) -> Dictionary:
	if not is_playable(id):
		return {}
	var out := {}
	for hero in Db.HERO_IDS:
		out[hero] = []
	var lay := LevelLayout.parse(Db.level(id))
	for m in lay.markers_of("extra"):
		var hero := str((m as Dictionary).get("hero", ""))
		if not out.has(hero):
			continue
		var mid := str((m as Dictionary).get("id", ""))
		var found := save != null and save.extras.has(LevelResult.marker_key(id, mid))
		(out[hero] as Array).append({"id": mid, "found": found})
	return out


## Everything a level card shows: {id, name, kind, cleared, unlocked, playable, recommended, extras}.
static func card(save: SaveGame, id: String) -> Dictionary:
	var f := find(id)
	var d: Dictionary = f.get("def", {}) if not f.is_empty() else {}
	var name := str(d.get("name", ""))
	var kind := str(d.get("kind", "level"))
	if is_dev_room(id):
		name = str(Db.level(id).get("name", id))
		kind = "dev"
	return {
		"id": id, "name": name if name != "" else id, "kind": kind,
		"cleared": save.cleared.has(id) and not is_dev_room(id),
		"unlocked": is_unlocked(save, id), "playable": is_playable(id),
		"recommended": int(d.get("recommended", 1)), "extras": extras_slots(id, save),
	}


## True when a one-time marker of `level_id` (a chest, heart container or folklore page) was
## used up on an earlier run (save.opened). The Level builds it open / leaves it out; the
## Task 9 resume reuses this.
static func is_taken(save: SaveGame, level_id: String, marker_id: String) -> bool:
	return save != null and save.opened.has(LevelResult.opened_key(level_id, marker_id))


## The dev room ids (the "Dev rooms" strip under World 1).
static func dev_rooms() -> Array:
	return Array(Db.DEV_LEVELS)


## The first unlocked, playable, uncleared level (the map's highlight), else "".
static func next_level(save: SaveGame) -> String:
	for w in range(1, WORLDS + 1):
		for d in levels(w):
			var id := str((d as Dictionary).get("id", ""))
			if is_unlocked(save, id) and is_playable(id) and not save.cleared.has(id):
				return id
	return ""
