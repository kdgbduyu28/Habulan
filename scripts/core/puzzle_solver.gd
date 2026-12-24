class_name PuzzleSolver
extends RefCounted
## Per-hero puzzle solver for the validator. Pure: no nodes. `puzzle` is a hero's
## data/heroes.json `puzzle` block: {sources: {name: range_cells}, heavy_block, breaks, ignite,
## reveal}. A fixpoint over LayoutValidator.reachable (the same rule as the exit check):
##   1. reach from the start with closed gates and unbroken barriers blocked, hidden slabs
##      walkable when they have a trail or the hero can reveal, and grown vines as ladders;
##   2. activate the sources that hero can trigger from what it reached;
##   3. open gates per mode and clear barriers it can break; repeat until nothing changes.
## Ranges are Euclidean in cells between cell centres. Ranged sources (range above 1: shot, lid,
## spell, card, ignite) also need grid line of sight (sees()): the cells on the line between the
## two centres must not hold a wall, a closed gate or an unbroken barrier whose top is more than
## 1 above the higher endpoint floor; void, water, bridges and lower floors never block. A target
## on a wall cell sits inside the wall's collision, so no ranged source reaches it. Melee (range
## 1) is unaffected.
##
## `opts`: {has_lantern: bool (default false), without: {hidden marker id: true}}. With
## has_lantern every hidden slab is walkable (the Spirit Lantern reveals them all); the
## validator's main checks run without it, so lantern routes never count for the exit.
## `has_charm` opens root tunnels. `without` drops hidden markers entirely (the "is it on the main path" check). `blocked`
## ({Vector2i: true}) makes cells unwalkable (the "can the key be skipped" check).


## {"reached": {Vector2i: true}, "active": {marker_id: true}} (active sources and open gates).
## Ranges up to this (cells) are melee: no line of sight needed.
const MELEE_RANGE := 1.0001
## Teks's gust reach in cells (kit gust_range 4 m over 2 m cells).
const GUST_RANGE := 2.0
## Heights (m) for line of sight, matching Gate.HEIGHT and Barrier.HEIGHT. Walls use
## LevelLayout.wall_top (their collision height), which grows next to raised floors.
const GATE_TOP := 3.0
const BARRIER_TOP := 3.0


static func solve(l: LevelLayout, puzzle: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var active: Dictionary = {}
	var starts: Array = l.markers_of("start")
	if starts.is_empty():
		return {"reached": {}, "active": active}
	var start := LayoutValidator.cell_of(starts[0])
	for t in ["brazier", "spirit_lantern_post"]:
		for m in l.markers_of(t):
			if bool((m as Dictionary).get("lit", false)):
				active[_id(m)] = true
	for m in pre_open_gates(l):
		active[_id(m)] = true
	var reached: Dictionary = {}
	var rounds := 0
	while true:
		rounds += 1
		reached = LayoutValidator.reachable(l, start, _overrides(l, puzzle, active, opts), hops(l, active, opts))
		var changed := _activate(l, puzzle, reached, active)
		if not changed or rounds > 512:
			break
	return {"reached": reached, "active": active}


## Moves longer than a step (Vector2i -> [Vector2i]): every bounce mushroom one way, every powered
## lift both ways, and root tunnels with `has_charm` (the Burrow Charm). `all` counts every lift.
static func hops(l: LevelLayout, active: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	for m in l.markers_of("bounce"):
		_hop(out, LayoutValidator.cell_of(m), LayoutValidator.to_cell(m))
	for m in l.markers_of("lift"):
		if active.has(_id(m)) or bool(opts.get("all", false)):
			_hop(out, LayoutValidator.cell_of(m), LayoutValidator.to_cell(m))
			_hop(out, LayoutValidator.to_cell(m), LayoutValidator.cell_of(m))
	if bool(opts.get("has_charm", false)):
		for m in l.markers_of("root_tunnel"):
			_hop(out, LayoutValidator.cell_of(m), LayoutValidator.cell_of(l.marker(str((m as Dictionary).get("to", "")))))
	var items: Dictionary = opts.get("items", {})
	var routes := WorldPacks.item_routes()
	for type in routes:
		if items.has(str(routes[type])):
			for m in l.markers_of(str(type)):
				_hop(out, LayoutValidator.cell_of(m), LayoutValidator.to_cell(m))
	for p in WorldPacks.all():
		for h in p.hops(l, active, opts):
			_hop(out, (h as Array)[0], (h as Array)[1])
	return out


static func _hop(out: Dictionary, from: Vector2i, to: Vector2i) -> void:
	if from.x < 0 or to.x < 0:
		return
	if not out.has(from):
		out[from] = []
	(out[from] as Array).append(to)


## The extra's cell was reached and, if it is hidden, this hero can reveal it (or carries the
## Spirit Lantern).
static func collectable(_l: LevelLayout, puzzle: Dictionary, extra: Dictionary, solved: Dictionary,
		has_lantern := false) -> bool:
	var c := LayoutValidator.cell_of(extra)
	if c.x < 0:
		return false
	var reached: Dictionary = solved.get("reached", {})
	if not reached.has(c):
		return false
	return not bool(extra.get("hidden", false)) or bool(puzzle.get("reveal", false)) or has_lantern


## Gates the solver treats as open from the start: `requires_item` gates (the campaign
## unlocks enforce the order) and encounter gates (fights are always winnable).
static func pre_open_gates(l: LevelLayout) -> Array:
	var out: Array = []
	var enc: Dictionary = {}
	for e in l.markers_of("encounter"):
		var g: Variant = (e as Dictionary).get("gates", [])
		if g is Array:
			for id in (g as Array):
				enc[str(id)] = true
	for m in l.markers_of("gate"):
		if str((m as Dictionary).get("requires_item", "")) != "" or enc.has(_id(m)):
			out.append(m)
	return out


## The cell a gate leaves when open: its grid cell, or for a bridge-style gate a plank floor
## at the cell's height (the cell under it is water or void).
static func open_gate_cell(l: LevelLayout, m: Dictionary) -> Variant:
	if str(m.get("style", "wall")) != "bridge":
		return null
	var c := LayoutValidator.cell_of(m)
	return {"piece": "bridge", "h": int(l.cell_at(c.x, c.y).get("h", 0)), "dir": ""}


static func _id(m: Variant) -> String:
	return str((m as Dictionary).get("id", ""))


static func _sources(puzzle: Dictionary) -> Dictionary:
	var s: Variant = puzzle.get("sources", {})
	return s if s is Dictionary else {}


## Cell overrides for LayoutValidator.reachable given what is active so far.
static func _overrides(l: LevelLayout, puzzle: Dictionary, active: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var o: Dictionary = {}
	var reveal := bool(puzzle.get("reveal", false)) or bool(opts.get("has_lantern", false))
	var without: Dictionary = opts.get("without", {}) if opts.get("without", {}) is Dictionary else {}
	for m in l.markers_of("hidden"):
		if without.has(_id(m)):
			continue
		if not (bool((m as Dictionary).get("trail", false)) or reveal):
			continue
		var h := int((m as Dictionary).get("h", 0))
		var cells: Variant = (m as Dictionary).get("cells", [])
		if not cells is Array:
			continue
		for c in (cells as Array):
			if c is Array and (c as Array).size() == 2:
				o[Vector2i(int(c[0]), int(c[1]))] = {"piece": "floor", "h": h, "dir": ""}
	for m in l.markers_of("seed_spot"):
		if not active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		var under: Dictionary = l.cell_at(c.x, c.y)
		var base := int(under.get("base", 0)) if str(under.get("piece", "")) == "ladder" else int(under.get("h", 0))
		o[c] = {"piece": "ladder", "h": maxi(1, int((m as Dictionary).get("top", 1))), "base": base,
				"dir": str((m as Dictionary).get("dir", "n"))}
	for m in l.markers_of("gate"):
		if not active.has(_id(m)):
			o[LayoutValidator.cell_of(m)] = {}
		else:
			var open_cell: Variant = open_gate_cell(l, m)
			if open_cell is Dictionary:
				o[LayoutValidator.cell_of(m)] = open_cell
	for m in l.markers_of("barrier"):
		if not active.has(_id(m)):
			o[LayoutValidator.cell_of(m)] = {}
	var blocked: Variant = opts.get("blocked", {})
	for p in WorldPacks.all():
		o.merge(p.overrides(l, puzzle, active, opts), true)
	if blocked is Dictionary:
		for c in (blocked as Dictionary):
			o[c] = {}
	return o


## The cell overrides for LayoutValidator.reachable (see _overrides).
static func overrides_for(l: LevelLayout, puzzle: Dictionary, active: Dictionary, opts: Dictionary = {}) -> Dictionary:
	return _overrides(l, puzzle, active, opts)


## One activation pass. Returns true when anything new became active.
static func _activate(l: LevelLayout, puzzle: Dictionary, reached: Dictionary, active: Dictionary) -> bool:
	var changed := false
	var tops := closed_tops(l, active)
	var sources := _sources(puzzle)
	var ignite := str(puzzle.get("ignite", ""))
	var can_ignite := ignite != "" and sources.has(ignite)
	var ignite_range := float(sources.get(ignite, 0.0)) if can_ignite else 0.0
	# Switches: a source the hero has and the switch accepts, in range of a reached cell.
	for m in l.markers_of("switch"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		for src in PuzzleLogic.switch_accepts(m):
			# For a switch a hero's "spell" is the spark; the gust is its own pseudo-source,
			# cast by the "spell" hero out to GUST_RANGE.
			if src == PuzzleLogic.GUST:
				if sources.has("spell") and _in_range(l, tops, reached, c, minf(GUST_RANGE, float(sources["spell"]))):
					active[_id(m)] = true
					changed = true
					break
				continue
			if sources.has(src) and _in_range(l, tops, reached, c, float(sources[src])):
				active[_id(m)] = true
				changed = true
				break
	# Plates: standing counts when allowed; otherwise its block must be reachable and movable.
	for m in l.markers_of("plate"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		if not reached.has(c):
			continue
		var ok := bool((m as Dictionary).get("stand", false))
		if not ok:
			var b: Dictionary = l.marker(str((m as Dictionary).get("block", "")))
			if not b.is_empty() and str(b.get("type", "")) == "block":
				var light := str(b.get("weight", "light")) != "heavy"
				ok = reached.has(LayoutValidator.cell_of(b)) and (light or bool(puzzle.get("heavy_block", false)))
		if ok:
			active[_id(m)] = true
			changed = true
	# Braziers: ignite from range, or carry a reached torch from reached fire.
	var torch_reached := false
	var fire_reached := false
	for m in l.markers_of("torch"):
		if reached.has(LayoutValidator.cell_of(m)):
			torch_reached = true
			if bool((m as Dictionary).get("lit", false)):
				fire_reached = true
	for t in ["brazier", "spirit_lantern_post"]:
		for m in l.markers_of(t):
			if active.has(_id(m)) and _near(reached, LayoutValidator.cell_of(m)):
				fire_reached = true
	for m in l.markers_of("brazier"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		var ok := can_ignite and _in_range(l, tops, reached, c, ignite_range)
		if not ok:
			ok = _near(reached, c) and torch_reached and fire_reached
		if ok:
			active[_id(m)] = true
			changed = true
	# Spirit lantern posts: like a brazier, plus the empty-handed kindle any hero can do
	# standing next to it.
	for m in l.markers_of("spirit_lantern_post"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		if _near(reached, c) or (can_ignite and _in_range(l, tops, reached, c, ignite_range)):
			active[_id(m)] = true
			changed = true
	# Levers: pulled from a reached neighbouring cell (or its own); a heavy one only by a
	# hero with heavy_block.
	for m in l.markers_of("lever"):
		if active.has(_id(m)):
			continue
		var heavy := str((m as Dictionary).get("weight", "light")) == "heavy"
		if heavy and not bool(puzzle.get("heavy_block", false)):
			continue
		if _near(reached, LayoutValidator.cell_of(m)):
			active[_id(m)] = true
			changed = true
	# Seed spots: only a slingshot seed grows them.
	for m in l.markers_of("seed_spot"):
		if active.has(_id(m)) or not sources.has("shot"):
			continue
		if _in_range(l, tops, reached, LayoutValidator.cell_of(m), float(sources["shot"])):
			active[_id(m)] = true
			changed = true
	# Nests: beaten by walking up to them.
	for m in l.markers_of("nest"):
		if not active.has(_id(m)) and _near(reached, LayoutValidator.cell_of(m)):
			active[_id(m)] = true
			changed = true
	# Barriers: broken next to it by a hero who breaks that material; wood also burns.
	var breaks: Variant = puzzle.get("breaks", [])
	for m in l.markers_of("barrier"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		var mat := str((m as Dictionary).get("material", "wood"))
		var ok := breaks is Array and (breaks as Array).has(mat) and _adjacent(reached, c)
		if not ok and mat == "wood" and can_ignite:
			ok = _in_range(l, tops, reached, c, ignite_range)
		if ok:
			active[_id(m)] = true
			changed = true
	# Tools and lift crystals: picked up by walking onto them.
	for m in l.markers_of("tool"):
		if not active.has(_id(m)) and reached.has(LayoutValidator.cell_of(m)):
			active[_id(m)] = true
			changed = true
	# Gates and lifts: open per mode over the sources linked to them.
	for p in WorldPacks.all():
		changed = p.activate(l, puzzle, reached, active) or changed
	var sinks: Array = l.markers_of("gate") + l.markers_of("lift")
	for type in WorldPacks.list("sink_types"):
		sinks.append_array(l.markers_of(type))
	for m in sinks:
		if active.has(_id(m)):
			continue
		var states: Array[bool] = []
		for link in l.links:
			if str((link as Array)[1]) == _id(m):
				states.append(active.has(str((link as Array)[0])))
		if PuzzleLogic.gate_open(str((m as Dictionary).get("mode", "all")), states):
			active[_id(m)] = true
			changed = true
	return changed


## Some reached cell lies within `r` cells (Euclidean, centre to centre) of `c`, with line of
## sight when `r` is above 1 (a ranged source). `tops` is closed_tops() for this pass.
static func _in_range(l: LevelLayout, tops: Dictionary, reached: Dictionary, c: Vector2i, r: float) -> bool:
	if r <= 0.0:
		return false
	for k in reached:
		if Vector2(k - c).length() <= r + 0.0001:
			if r <= MELEE_RANGE or sees(l, k, c, tops):
				return true
	return false


## The top height of each closed gate (wall style) and unbroken barrier cell ({Vector2i: top}).
static func closed_tops(l: LevelLayout, active: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for m in l.markers_of("gate"):
		if active.has(_id(m)) or str((m as Dictionary).get("style", "wall")) == "bridge":
			continue
		var c := LayoutValidator.cell_of(m)
		out[c] = float(_floor_h(l.cell_at(c.x, c.y))) + GATE_TOP
	for m in l.markers_of("barrier"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		out[c] = float(_floor_h(l.cell_at(c.x, c.y))) + BARRIER_TOP
	return out


## Grid line of sight from cell `a` (where the hero stands) to cell `b` (the target). `tops` is
## closed_tops(); pass {} when every gate is open and every barrier broken.
static func sees(l: LevelLayout, a: Vector2i, b: Vector2i, tops: Dictionary = {}) -> bool:
	if str(l.cell_at(b.x, b.y).get("piece", "")) == "wall":
		return false  # the object stands inside the wall's collision box
	var limit := float(maxi(_floor_h(l.cell_at(a.x, a.y)),
			_floor_h(l.cell_at(b.x, b.y)))) + 1.0
	for step in line_cells(a, b):
		var cells: Array = step
		if cells.size() == 2:
			# The line passes exactly through a corner: blocked only when both sides block.
			if _top(l, cells[0], tops) > limit and _top(l, cells[1], tops) > limit:
				return false
		elif _top(l, cells[0], tops) > limit:
			return false
	return true


## The cells strictly between `a` and `b` along the line joining their centres (supercover).
## Each entry is [cell], or [side_a, side_b] where the line crosses a grid corner exactly.
static func line_cells(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var dx := absi(b.x - a.x)
	var dy := absi(b.y - a.y)
	var sx := 1 if b.x > a.x else -1
	var sy := 1 if b.y > a.y else -1
	var x := a.x
	var y := a.y
	var nx := 0
	var ny := 0
	while nx < dx or ny < dy:
		var decision := (1 + 2 * nx) * dy - (1 + 2 * ny) * dx
		if decision == 0:
			out.append([Vector2i(x + sx, y), Vector2i(x, y + sy)])
			x += sx
			y += sy
			nx += 1
			ny += 1
		elif decision < 0:
			x += sx
			nx += 1
		else:
			y += sy
			ny += 1
		if Vector2i(x, y) != b:
			out.append([Vector2i(x, y)])
	return out


## How high cell `c` stands for line of sight: a closed gate or barrier's top, a wall's
## LevelLayout.wall_top (the same height as its collision box), a floor's height; void, water
## and bridges never block.
static func _top(l: LevelLayout, c: Vector2i, tops: Dictionary) -> float:
	if tops.has(c):
		return float(tops[c])
	var cell := l.cell_at(c.x, c.y)
	if cell.is_empty():
		return -INF
	match str(cell.get("piece", "")):
		"wall":
			return l.wall_top(c.x, c.y)
		"water", "bridge":
			return -INF
	return float(_floor_h(cell))


## `c` is reached or 4-adjacent to a reached cell.
static func _near(reached: Dictionary, c: Vector2i) -> bool:
	return reached.has(c) or _adjacent(reached, c)


static func _adjacent(reached: Dictionary, c: Vector2i) -> bool:
	for d in LayoutValidator.NEIGHBOURS:
		if reached.has(c + d):
			return true
	return false


## A cell's walkable height (a ladder's is its base), as LevelBuilder.floor_height.
static func _floor_h(c: Dictionary) -> int:
	if str(c.get("piece", "")) == "ladder":
		return int(c.get("base", 0))
	return int(c.get("h", 0))
