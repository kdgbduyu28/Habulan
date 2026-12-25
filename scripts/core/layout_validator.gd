class_name LayoutValidator
extends RefCounted
## Structural checks and reachability for a parsed LevelLayout. Pure: no nodes, no I/O.

const MUST_BE_WALKABLE: PackedStringArray = [
	"start", "checkpoint", "enemy", "block", "exit", "chest", "heart", "folklore",
	"npc", "quest_item", "trap", "secret", "key_item", "encounter",
	"bounce", "tool", "lift", "roller", "glowbug", "root_tunnel",
]
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
]
## Marker types that may start a link (anything with is_active() in the level).
const SOURCE_TYPES: PackedStringArray = [
	"switch", "plate", "brazier", "seed_spot", "nest", "barrier", "spirit_lantern_post", "lever",
	"tool",
]
## Boss kinds whose death releases `hidden_until_boss` markers.
const BOSS_KINDS: PackedStringArray = ["aswang", "duwende_king"]
## The furthest (cells, Euclidean) and highest (levels) a bounce mushroom throws.
const BOUNCE_REACH := 7.0
const BOUNCE_RISE := 5

## How close (cells, Chebyshev) a hint must be to its puzzle.
const HINT_RANGE := 3


static func is_boss(kind: String) -> bool:
	return BOSS_KINDS.has(kind) or WorldPacks.list("boss_kinds").has(kind)


static func source_types() -> PackedStringArray:
	return WorldPacks.list("source_types", SOURCE_TYPES)


static func validate(l: LevelLayout) -> PackedStringArray:
	var out := PackedStringArray(l.errors)
	var starts: Array = l.markers_of("start")
	var exits: Array = l.markers_of("exit")
	if starts.size() != 1:
		out.append("level needs exactly one start, found %d" % starts.size())
	if exits.is_empty():
		out.append("level needs at least one exit, found none")
	for type in WorldPacks.list("walkable_types", MUST_BE_WALKABLE):
		for m in l.markers_of(type):
			var at: Vector2i = _cell_of(m)
			if at.x < 0 or not _in_grid(l, at):
				continue  # bad `at` or outside the grid: already reported by the parser
			if not l.is_walkable(at.x, at.y):
				out.append("%s '%s' at [%d, %d] is not on a walkable cell"
						% [type, str((m as Dictionary).get("id", "")), at.x, at.y])
	_check_huts(l, out)
	_check_encounters(l, out)
	_check_source_cells(l, out)
	_check_boss_rewards(l, out)
	_check_hints(l, out)
	_check_travel(l, out)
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
			var seen: Dictionary = reachable(l, s, trail_overrides(l), PuzzleSolver.hops(l, {}, {"all": true}))
			for m in exits:
				var e: Vector2i = _cell_of(m)
				if e.x >= 0 and l.is_walkable(e.x, e.y) and not seen.has(e):
					out.append("exit unreachable: '%s' at [%d, %d] cannot be reached from the start"
							% [str((m as Dictionary).get("id", "")), e.x, e.y])
			if not exits.is_empty():
				_check_heroes(l, exits, out)
				_check_lantern_routes(l, exits, out)
				_check_main_path(l, exits, out)
				_check_stranded(l, exits, out)
				_check_tunnels(l, out)
				_check_item_routes(l, exits, out)
	for p in WorldPacks.all():
		out.append_array(p.check(l, out))
	return out


## Bounce mushrooms and lifts land on a walkable `to` cell a bounce can reach; belts and rollers
## stay on walkable cells; a root tunnel's `to` names another tunnel that leads back.
static func _check_travel(l: LevelLayout, out: PackedStringArray) -> void:
	for type in ["bounce", "lift", "roller"]:
		for m in l.markers_of(type):
			var mid := str((m as Dictionary).get("id", ""))
			var from := _cell_of(m)
			var to := to_cell(m)
			if from.x < 0 or to.x < 0 or not l.is_walkable(to.x, to.y):
				out.append("%s '%s' needs a walkable `to` cell" % [type, mid])
				continue
			var rise := _top_h(l.cell_at(to.x, to.y)) - _top_h(l.cell_at(from.x, from.y))
			if type == "bounce" and (Vector2(to - from).length() > BOUNCE_REACH or rise > BOUNCE_RISE):
				out.append("bounce '%s' can't throw that far" % mid)
			if type == "roller" and (rise != 0 or (from.x != to.x and from.y != to.y)):
				out.append("roller '%s' must roll straight on level ground" % mid)
	for m in l.markers_of("conveyor"):
		for c in marker_cells(m):
			if not l.is_walkable(c.x, c.y):
				out.append("conveyor '%s' covers [%d, %d], which isn't walkable" % [str((m as Dictionary).get("id", "")), c.x, c.y])
	for m in l.markers_of("root_tunnel"):
		var other := l.marker(str((m as Dictionary).get("to", "")))
		if str(other.get("type", "")) != "root_tunnel" or str(other.get("to", "")) != str((m as Dictionary).get("id", "")):
			out.append("root tunnel '%s' has no matching other end" % str((m as Dictionary).get("id", "")))


## Every root tunnel leads somewhere real: with the Burrow Charm some hero reaches it.
static func _check_tunnels(l: LevelLayout, out: PackedStringArray) -> void:
	var tunnels := l.markers_of("root_tunnel")
	if tunnels.is_empty():
		return
	var solves := _solves(l, {"has_charm": true})
	for m in tunnels:
		var ok := false
		for id in solves:
			ok = ok or (((solves[id] as Dictionary).solved as Dictionary).reached as Dictionary).has(_cell_of(m))
		if not ok:
			out.append("root tunnel '%s' can't be reached with the Burrow Charm" % str((m as Dictionary).get("id", "")))


## A way only a world reward opens lands on walkable ground, some hero with every reward reaches
## it, and nobody who takes it is stuck: from its landing an exit can still be reached.
static func _check_item_routes(l: LevelLayout, exits: Array, out: PackedStringArray) -> void:
	var routes := WorldPacks.item_routes()
	var found: Array = []
	for type in routes:
		found.append_array(l.markers_of(str(type)))
	if found.is_empty():
		return
	var solves := _solves(l, {"has_charm": true, "items": WorldPacks.every_item()})
	for m in found:
		var mid := str((m as Dictionary).get("id", ""))
		var to := to_cell(m)
		if to.x < 0 or not l.is_walkable(to.x, to.y):
			out.append("%s '%s' needs a walkable `to` cell" % [str((m as Dictionary).type), mid])
			continue
		var ok := false
		var back := false
		for id in solves:
			var solved: Dictionary = (solves[id] as Dictionary).solved
			if not (solved.reached as Dictionary).has(_cell_of(m)):
				continue
			ok = true
			var opts := {"items": WorldPacks.every_item()}
			var seen := reachable(l, to, PuzzleSolver.overrides_for(l, (solves[id] as Dictionary).puzzle, solved.active, opts),
					PuzzleSolver.hops(l, solved.active, opts))
			for e in exits:
				back = back or seen.has(_cell_of(e))
		if not ok:
			out.append("%s '%s' can't be reached" % [str((m as Dictionary).type), mid])
		elif not back:
			out.append("%s '%s' has no way back" % [str((m as Dictionary).type), mid])


## A marker's `to: [col, row]` as a cell, or (-1, -1).
static func to_cell(m: Variant) -> Vector2i:
	return _cell_of({"at": (m as Dictionary).get("to")}) if m is Dictionary else Vector2i(-1, -1)


## A marker's `cells` ([[col, row], ...]).
static func marker_cells(m: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cells: Variant = m.get("cells", [])
	if cells is Array:
		for c in (cells as Array):
			if c is Array and (c as Array).size() == 2:
				out.append(Vector2i(int(c[0]), int(c[1])))
	return out


## Every hero's solve (hero id -> {reached, active}) for heroes with a puzzle block.
static func _solves(l: LevelLayout, opts: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	for id in Db.HERO_IDS:
		var p: Variant = Db.hero_def(str(id)).get("puzzle")
		if p is Dictionary and not (p as Dictionary).is_empty():
			out[str(id)] = {"puzzle": p, "solved": PuzzleSolver.solve(l, p, opts)}
	return out


## Nobody may be stranded: with the puzzles they can solve done, the exit can be reached from every
## cell a hero can get to (a drop into a walled yard, a one-way updraft to an islet).
static func _check_stranded(l: LevelLayout, exits: Array, out: PackedStringArray) -> void:
	if exits.is_empty():
		return
	for opts: Dictionary in [{}, {"has_charm": true, "items": WorldPacks.every_item()}]:
		var heroes := _solves(l, opts)
		for id in heroes:
			var solved: Dictionary = (heroes[id] as Dictionary).solved
			var over := PuzzleSolver.overrides_for(l, (heroes[id] as Dictionary).puzzle, solved.active, opts)
			var hops := PuzzleSolver.hops(l, solved.active, opts)
			var reached: Dictionary = solved.reached
			# Every step backwards, from the exits out.
			var into: Dictionary = {}
			for c: Vector2i in reached:
				var a := _cell(l, over, c)
				var next: Array = (hops.get(c, []) as Array).duplicate()
				for d in NEIGHBOURS:
					var n: Vector2i = c + d
					if reached.has(n) and _can_step(a, _cell(l, over, n)):
						next.append(n)
				for n in next:
					if not into.has(n):
						into[n] = []
					(into[n] as Array).append(c)
			var safe: Dictionary = {}
			var queue: Array = []
			for e in exits:
				if reached.has(_cell_of(e)):
					safe[_cell_of(e)] = true
					queue.append(_cell_of(e))
			if queue.is_empty():
				continue
			var head := 0
			while head < queue.size():
				for p in into.get(queue[head], []):
					if not safe.has(p):
						safe[p] = true
						queue.append(p)
				head += 1
			for c: Vector2i in reached:
				if not safe.has(c):
					out.append("%s can get to [%d, %d] but not from there to the exit (%d cells like it)"
							% [str(id), c.x, c.y, reached.size() - safe.size()])
					break


## Rules that need every hero's reach:
##   - a `key_item` (not `hidden_until_boss`) is reached by every hero, and the exit can't be
##     reached with its cell removed (so nobody leaves without it: the shrine key soft-lock);
##   - every listed non-flying enemy of an encounter stands on a cell every hero reaches.
static func _check_main_path(l: LevelLayout, exits: Array, out: PackedStringArray) -> void:
	var keys: Array = []
	for m in l.markers_of("key_item"):
		if not bool((m as Dictionary).get("hidden_until_boss", false)):
			keys.append(m)
	var encs: Array = l.markers_of("encounter")
	if keys.is_empty() and encs.is_empty():
		return
	var heroes := _solves(l)
	for m in keys:
		var kid := str((m as Dictionary).get("id", ""))
		var at := _cell_of(m)
		for id in heroes:
			var reached: Dictionary = ((heroes[id] as Dictionary).solved as Dictionary).reached
			if not reached.has(at):
				out.append("key '%s' is not on the main path for %s" % [kid, id])
				continue
			var cut := PuzzleSolver.solve(l, (heroes[id] as Dictionary).puzzle, {"blocked": {at: true}})
			if _reaches_exit(cut, exits):
				out.append("key '%s' can be skipped by %s" % [kid, id])
	for e in encs:
		var eid := str((e as Dictionary).get("id", ""))
		var ids: Variant = (e as Dictionary).get("enemies", [])
		if not ids is Array:
			continue
		for x in (ids as Array):
			var em := l.marker(str(x))
			if em.is_empty() or str(em.get("type", "")) != "enemy":
				continue
			if str(Db.enemy(str(em.get("kind", "forest_imp"))).get("brain", "melee")) == "flier":
				continue
			var c := _cell_of(em)
			for id in heroes:
				if not (((heroes[id] as Dictionary).solved as Dictionary).reached as Dictionary).has(c):
					out.append("encounter '%s' enemy '%s' can't be reached by %s" % [eid, str(x), id])


## Every `hint` marker's `kind` must be one LevelBuilder draws (LevelLayout.HINT_KINDS); this is
## always checked. With `hints_required`, every switch, barrier and lever (unless `"secret": true`)
## also needs a `hint` marker within HINT_RANGE cells (Chebyshev). Plates, braziers and seed spots
## need none: each is its own visible clue (a plate on the floor, an unlit brazier, a soil patch),
## whereas a switch, barrier or lever doesn't say what it does or that it matters.
static func _check_hints(l: LevelLayout, out: PackedStringArray) -> void:
	for h in l.markers_of("hint"):
		var kind := str((h as Dictionary).get("kind", "glow"))
		if not LevelLayout.HINT_KINDS.has(kind):
			out.append("hint '%s' has unknown kind '%s'" % [str((h as Dictionary).get("id", "")), kind])
	if not l.hints_required:
		return
	var hints: Array[Vector2i] = []
	for h in l.markers_of("hint"):
		var hc := _cell_of(h)
		if hc.x >= 0:
			hints.append(hc)
	for type in ["switch", "barrier", "lever"]:
		for m in l.markers_of(type):
			if bool((m as Dictionary).get("secret", false)):
				continue
			var at := _cell_of(m)
			if at.x < 0 or not _in_grid(l, at):
				continue  # already reported by the parser
			var near := false
			for hc in hints:
				if maxi(absi(hc.x - at.x), absi(hc.y - at.y)) <= HINT_RANGE:
					near = true
					break
			if not near:
				out.append("puzzle '%s' has no hint within %d cells" % [str((m as Dictionary).get("id", "")), HINT_RANGE])


## Big decor (huts, landmarks) is solid, so every cell it covers must be a wall cell.
static func _check_huts(l: LevelLayout, out: PackedStringArray) -> void:
	var solid: Array = []
	for type in LevelLayout.solid_decor():
		solid.append_array(l.markers_of(type))
	for m in solid:
		var at := _cell_of(m)
		if at.x < 0 or not _in_grid(l, at):
			continue  # already reported by the parser
		var hid := str((m as Dictionary).get("id", ""))
		var sz := clampi(int((m as Dictionary).get("size", 1)), 1, 3)
		for dr in sz:
			for dc in sz:
				var c := at + Vector2i(dc, dr)
				if str(l.cell_at(c.x, c.y).get("piece", "")) != "wall":
					out.append("%s '%s' covers walkable cell [%d, %d]"
							% [str((m as Dictionary).get("type", "")), hid, c.x, c.y])


## Whether `c` lies inside the grid's width and depth.
static func _in_grid(l: LevelLayout, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < l.width and c.y < l.depth


## A lever or spirit lantern post stands on a walkable or wall cell (never void or water).
static func _check_source_cells(l: LevelLayout, out: PackedStringArray) -> void:
	for type in ["lever", "spirit_lantern_post"]:
		for m in l.markers_of(type):
			var at := _cell_of(m)
			if at.x < 0 or not _in_grid(l, at):
				continue  # reported by the parser
			var c := l.cell_at(at.x, at.y)
			if not (l.is_walkable(at.x, at.y) or str(c.get("piece", "")) == "wall"):
				out.append("%s '%s' at [%d, %d] must be on a walkable or wall cell"
						% [type, str((m as Dictionary).get("id", "")), at.x, at.y])


## `hidden_until_boss` exits, hearts and key items need a boss (an enemy marker of BOSS_KINDS)
## whose death releases them.
static func _check_boss_rewards(l: LevelLayout, out: PackedStringArray) -> void:
	var has_boss := false
	for m in l.markers_of("enemy"):
		if is_boss(str((m as Dictionary).get("kind", ""))):
			has_boss = true
	if has_boss:
		return
	for type in ["exit", "heart", "key_item"]:
		for m in l.markers_of(type):
			if bool((m as Dictionary).get("hidden_until_boss", false)):
				out.append("%s '%s' is hidden_until_boss but the level has no boss"
						% [type, str((m as Dictionary).get("id", ""))])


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
	# Packs' own floors, as if everything that can turn them on were on.
	var on: Dictionary = {}
	for m in l._markers:
		on[str((m as Dictionary).get("id", ""))] = true
	for p in WorldPacks.all():
		o.merge(p.overrides(l, {}, on, {"all": true}), true)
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
				elif pair[1] == "gate" and (str(m.get("flag", "")) != "" or str(m.get("requires_item", "")) != ""
						or str(m.get("style", "wall")) == "bridge"):
					out.append("encounter '%s' gate '%s' can't also have a flag, requires_item or bridge style"
							% [eid, str(id)])


## A link runs from a source marker to a gate or a crystal lift.
static func _check_link_types(l: LevelLayout, link: Array, out: PackedStringArray) -> void:
	var from_m: Dictionary = l.marker(str(link[0]))
	var to_m: Dictionary = l.marker(str(link[1]))
	var to_type := str(to_m.get("type", ""))
	var from_type := str(from_m.get("type", ""))
	if to_type != "gate" and to_type != "lift" and not WorldPacks.list("sink_types").has(to_type):
		out.append("link %s must end at a gate or lift, but '%s' is a %s" % [str(link), str(link[1]), to_type])
	if not source_types().has(from_type):
		out.append("link %s must start at a source (%s), but '%s' is a %s"
				% [str(link), ", ".join(source_types()), str(link[0]), from_type])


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
## `hops` (Vector2i -> [Vector2i]) are longer moves: bounce mushrooms, lifts and root tunnels.
static func reachable(l: LevelLayout, from: Vector2i, overrides: Dictionary = {}, hops: Dictionary = {}) -> Dictionary:
	var seen: Dictionary = {}
	if not _walkable(l, overrides, from):
		return seen
	seen[from] = true
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for far in hops.get(cur, []):
			if not seen.has(far) and _walkable(l, overrides, far):
				seen[far] = true
				queue.append(far)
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


## One 4-neighbour step from cell `a` to cell `b`. A ladder counts as its top (base + h) for the
## other side's checks, so ladder to ladder compares spans with real heights. From a ladder:
## any height it spans, one ledge above its top (climb, then step up), or a drop below its base.
static func _can_step(a: Dictionary, b: Dictionary) -> bool:
	var pa: String = str(a.piece)
	var pb: String = str(b.piece)
	if pa == "ramp" or pb == "ramp":
		return true
	var ha := _top_h(a)
	var hb := _top_h(b)
	if pa == "ladder" and _ladder_reaches(a, hb):
		return true
	if pb == "ladder" and _ladder_reaches(b, ha):
		return true
	if pa == "ladder":
		return hb == ha + 1 or hb < int(a.get("base", 0))
	# Standard rule; a ladder entered from above is a drop onto its top.
	return hb <= ha or hb == ha + 1


## A cell's height for stepping: a ladder's top (base + h), else its h.
static func _top_h(c: Dictionary) -> int:
	if str(c.get("piece", "")) == "ladder":
		return int(c.get("base", 0)) + int(c.h)
	return int(c.h)


## True when the ladder spans height `h`, i.e. base <= h <= base + climb.
static func _ladder_reaches(ladder: Dictionary, h: int) -> bool:
	var base: int = int(ladder.get("base", 0))
	return h >= base and h <= base + int(ladder.h)
