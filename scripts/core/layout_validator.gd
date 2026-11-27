class_name LayoutValidator
extends RefCounted
## Structural checks and reachability for a parsed LevelLayout. Pure: no nodes, no I/O.

const MUST_BE_WALKABLE: PackedStringArray = [
	"start", "checkpoint", "enemy", "block", "exit", "chest", "heart", "folklore",
	"npc", "quest_item", "trap", "secret", "key_item", "encounter",
]
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
]
## Marker types that may start a link (anything with is_active() in the level).
const SOURCE_TYPES: PackedStringArray = [
	"switch", "plate", "brazier", "seed_spot", "nest", "barrier", "spirit_lantern_post", "lever",
]


static func validate(l: LevelLayout) -> PackedStringArray:
	var out := PackedStringArray(l.errors)
	var starts: Array = l.markers_of("start")
	var exits: Array = l.markers_of("exit")
	if starts.size() != 1:
		out.append("level needs exactly one start, found %d" % starts.size())
	if exits.is_empty():
		out.append("level needs at least one exit, found none")
	for type in MUST_BE_WALKABLE:
		for m in l.markers_of(type):
			var at: Vector2i = _cell_of(m)
			if at.x < 0:
				continue  # bad `at`: already reported by the parser
			if not l.is_walkable(at.x, at.y):
				out.append("%s '%s' at [%d, %d] is not on a walkable cell"
						% [type, str((m as Dictionary).get("id", "")), at.x, at.y])
	_check_encounters(l, out)
	for link in l.links:
		var known := true
		for end in (link as Array):
			if (l.marker(str(end))).is_empty():
				out.append("link %s names unknown marker id '%s'" % [str(link), str(end)])
				known = false
		if known:
			_check_link_types(l, link as Array, out)
	if starts.size() == 1:
		var s: Vector2i = _cell_of(starts[0])
		if s.x >= 0 and l.is_walkable(s.x, s.y):
			var seen: Dictionary = reachable(l, s, trail_overrides(l))
			for m in exits:
				var e: Vector2i = _cell_of(m)
				if e.x >= 0 and l.is_walkable(e.x, e.y) and not seen.has(e):
					out.append("exit unreachable: '%s' at [%d, %d] cannot be reached from the start"
							% [str((m as Dictionary).get("id", "")), e.x, e.y])
			if not exits.is_empty():
				_check_heroes(l, exits, out)
				_check_lantern_routes(l, exits, out)
	return out


## Lantern routes (`hidden` / `chest` markers with `lantern: true`): never on the main path,
## and reachable with the Spirit Lantern. A lantern hidden route is "on the main path" when a
## hero reaches an exit with it but not without it (only a revealing hero walks it without the
## lantern). Every lantern route and lantern chest must be reached by some hero carrying the
## lantern.
static func _check_lantern_routes(l: LevelLayout, exits: Array, out: PackedStringArray) -> void:
	var routes: Array = []
	for m in l.markers_of("hidden"):
		if bool((m as Dictionary).get("lantern", false)):
			routes.append(m)
	var chests: Array = []
	for m in l.markers_of("chest"):
		if bool((m as Dictionary).get("lantern", false)):
			chests.append(m)
	if routes.is_empty() and chests.is_empty():
		return
	var puzzles: Dictionary = {}
	var lit: Dictionary = {}
	for id in Db.HERO_IDS:
		var p: Variant = Db.hero_def(str(id)).get("puzzle")
		if p is Dictionary and not (p as Dictionary).is_empty():
			puzzles[str(id)] = p
			lit[str(id)] = PuzzleSolver.solve(l, p, {"has_lantern": true})
	for m in routes:
		var rid := str((m as Dictionary).get("id", ""))
		for id in puzzles:
			var base: Dictionary = PuzzleSolver.solve(l, puzzles[id])
			if not _reaches_exit(base, exits):
				continue
			var cut: Dictionary = PuzzleSolver.solve(l, puzzles[id], {"without": {rid: true}})
			if not _reaches_exit(cut, exits):
				out.append("lantern route '%s' is on the main path" % rid)
				break
		var cells: Variant = (m as Dictionary).get("cells", [])
		var reached_any := false
		if cells is Array:
			for c in (cells as Array):
				if not (c is Array and (c as Array).size() == 2):
					continue
				for id in lit:
					if ((lit[id] as Dictionary).reached as Dictionary).has(Vector2i(int(c[0]), int(c[1]))):
						reached_any = true
		if not reached_any:
			out.append("lantern route '%s' can't be reached with the Spirit Lantern" % rid)
	for m in chests:
		var at := _cell_of(m)
		var ok := false
		for id in lit:
			if ((lit[id] as Dictionary).reached as Dictionary).has(at):
				ok = true
		if not ok:
			out.append("lantern chest '%s' can't be reached with the Spirit Lantern" % str((m as Dictionary).get("id", "")))


static func _reaches_exit(solved: Dictionary, exits: Array) -> bool:
	var reached: Dictionary = solved.get("reached", {})
	for e in exits:
		if reached.has(_cell_of(e)):
			return true
	return false


## Hidden platforms with `trail` are always solid in the level (HiddenPlatform), so the plain
## exit check walks them like floor at their `h`.
static func trail_overrides(l: LevelLayout) -> Dictionary:
	var o: Dictionary = {}
	for m in l.markers_of("hidden"):
		if not bool((m as Dictionary).get("trail", false)):
			continue
		var cells: Variant = (m as Dictionary).get("cells", [])
		if not cells is Array:
			continue
		for c in (cells as Array):
			if c is Array and (c as Array).size() == 2:
				o[Vector2i(int(c[0]), int(c[1]))] = {"piece": "floor", "h": int((m as Dictionary).get("h", 0)), "dir": ""}
	# A bridge-style gate spans water or void; the plain check (no puzzles) walks it.
	for m in l.markers_of("gate"):
		var open_cell: Variant = PuzzleSolver.open_gate_cell(l, m)
		if open_cell is Dictionary:
			o[_cell_of(m)] = open_cell
	return o


## An encounter's `enemies` must name enemy markers and its `gates` gate markers.
static func _check_encounters(l: LevelLayout, out: PackedStringArray) -> void:
	for e in l.markers_of("encounter"):
		var eid := str((e as Dictionary).get("id", ""))
		for pair in [["enemies", "enemy"], ["gates", "gate"]]:
			var ids: Variant = (e as Dictionary).get(pair[0], [])
			if not ids is Array:
				out.append("encounter '%s' %s must be a list of ids" % [eid, pair[0]])
				continue
			for id in (ids as Array):
				var m := l.marker(str(id))
				if m.is_empty() or str(m.get("type", "")) != pair[1]:
					out.append("encounter '%s' names '%s', which is not a %s marker" % [eid, str(id), pair[1]])


## A link runs from a source marker to a gate.
static func _check_link_types(l: LevelLayout, link: Array, out: PackedStringArray) -> void:
	var from_m: Dictionary = l.marker(str(link[0]))
	var to_m: Dictionary = l.marker(str(link[1]))
	var to_type := str(to_m.get("type", ""))
	var from_type := str(from_m.get("type", ""))
	if to_type != "gate":
		out.append("link %s must end at a gate, but '%s' is a %s" % [str(link), str(link[1]), to_type])
	if not SOURCE_TYPES.has(from_type):
		out.append("link %s must start at a source (%s), but '%s' is a %s"
				% [str(link), ", ".join(SOURCE_TYPES), str(link[0]), from_type])


## Per-hero checks with PuzzleSolver: every hero with a `puzzle` block reaches an exit, and
## (when the level demands extras) each hero has an extra only that hero can collect.
static func _check_heroes(l: LevelLayout, exits: Array, out: PackedStringArray) -> void:
	var puzzles: Dictionary = {}
	var solved: Dictionary = {}
	for id in Db.HERO_IDS:
		var p: Variant = Db.hero_def(str(id)).get("puzzle")
		if not p is Dictionary or (p as Dictionary).is_empty():
			continue
		puzzles[str(id)] = p
		solved[str(id)] = PuzzleSolver.solve(l, p)
	for id in solved:
		var reached: Dictionary = (solved[id] as Dictionary).get("reached", {})
		var any := false
		for m in exits:
			if reached.has(_cell_of(m)):
				any = true
		if not any:
			for m in exits:
				var e: Vector2i = _cell_of(m)
				out.append("exit unreachable for %s: '%s' at [%d, %d]"
						% [id, str((m as Dictionary).get("id", "")), e.x, e.y])
	if not l.extras_required:
		return
	var extras: Array = l.markers_of("extra")
	for id in solved:
		var mine: Array = []
		for m in extras:
			if str((m as Dictionary).get("hero", "")) == id:
				mine.append(m)
		if mine.is_empty():
			out.append("no extra for %s" % id)
		for m in mine:
			var xid := str((m as Dictionary).get("id", ""))
			if not PuzzleSolver.collectable(l, puzzles[id], m, solved[id]):
				out.append("extra '%s' not collectable by %s" % [xid, id])
			for other in solved:
				if other != id and PuzzleSolver.collectable(l, puzzles[other], m, solved[other]):
					out.append("extra '%s' for %s is also collectable by %s" % [xid, id, other])


## Every cell reachable from `from` by 4-neighbour steps over walkable cells. `overrides`
## (Vector2i -> cell dict, {} = not walkable) replaces grid cells; PuzzleSolver uses it for
## closed gates, unbroken barriers, hidden slabs and grown vines, so both checks share one rule.
static func reachable(l: LevelLayout, from: Vector2i, overrides: Dictionary = {}) -> Dictionary:
	var seen: Dictionary = {}
	if not _walkable(l, overrides, from):
		return seen
	seen[from] = true
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var a: Dictionary = _cell(l, overrides, cur)
		for d in NEIGHBOURS:
			var nxt: Vector2i = cur + d
			if seen.has(nxt) or not _walkable(l, overrides, nxt):
				continue
			if _can_step(a, _cell(l, overrides, nxt)):
				seen[nxt] = true
				queue.append(nxt)
	return seen


static func _cell(l: LevelLayout, overrides: Dictionary, c: Vector2i) -> Dictionary:
	if overrides.has(c):
		return overrides[c]
	return l.cell_at(c.x, c.y)


static func _walkable(l: LevelLayout, overrides: Dictionary, c: Vector2i) -> bool:
	var cell: Dictionary = _cell(l, overrides, c)
	return not cell.is_empty() and LevelLayout.WALKABLE.has(str(cell.get("piece", "")))


## Public form of _cell_of for PuzzleSolver.
static func cell_of(m: Variant) -> Vector2i:
	return _cell_of(m)


## Marker `at` as a cell, or (-1, -1) when it is missing or malformed.
static func _cell_of(m: Variant) -> Vector2i:
	if not m is Dictionary:
		return Vector2i(-1, -1)
	var at: Variant = (m as Dictionary).get("at")
	if not (at is Array and (at as Array).size() == 2):
		return Vector2i(-1, -1)
	var c: Variant = (at as Array)[0]
	var r: Variant = (at as Array)[1]
	if not ((c is float or c is int) and (r is float or r is int)):
		return Vector2i(-1, -1)
	var col: int = int(floorf(float(c)))
	var row: int = int(floorf(float(r)))
	if col < 0 or row < 0:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


static func _can_step(a: Dictionary, b: Dictionary) -> bool:
	var pa: String = str(a.piece)
	var pb: String = str(b.piece)
	if pa == "ramp" or pb == "ramp":
		return true
	var ha: int = int(a.h)
	var hb: int = int(b.h)
	if pa == "ladder" and _ladder_reaches(a, hb):
		return true
	if pb == "ladder" and _ladder_reaches(b, ha):
		return true
	# Standard rule on the cells' own heights; a ladder entered from above is a drop onto its top.
	if pb == "ladder":
		hb = int(b.get("base", 0)) + int(b.h)
	if pa == "ladder":
		return false
	return hb <= ha or hb == ha + 1


## True when the ladder spans height `h`, i.e. base <= h <= base + climb.
static func _ladder_reaches(ladder: Dictionary, h: int) -> bool:
	var base: int = int(ladder.get("base", 0))
	return h >= base and h <= base + int(ladder.h)
