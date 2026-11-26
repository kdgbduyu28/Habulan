class_name PuzzleSolver
extends RefCounted
## Per-hero puzzle solver for the validator. Pure: no nodes. `puzzle` is a hero's
## data/heroes.json `puzzle` block: {sources: {name: range_cells}, heavy_block, breaks, ignite,
## reveal}. A fixpoint over LayoutValidator.reachable (the same rule as the exit check):
##   1. reach from the start with closed gates and unbroken barriers blocked, hidden slabs
##      walkable when they have a trail or the hero can reveal, and grown vines as ladders;
##   2. activate the sources that hero can trigger from what it reached;
##   3. open gates per mode and clear barriers it can break; repeat until nothing changes.
## Ranges are Euclidean in cells between cell centres and ignore walls (a known approximation;
## level notes should keep line of sight in mind).


## {"reached": {Vector2i: true}, "active": {marker_id: true}} (active sources and open gates).
static func solve(l: LevelLayout, puzzle: Dictionary) -> Dictionary:
	var active: Dictionary = {}
	var starts: Array = l.markers_of("start")
	if starts.is_empty():
		return {"reached": {}, "active": active}
	var start := LayoutValidator.cell_of(starts[0])
	for m in l.markers_of("brazier"):
		if bool((m as Dictionary).get("lit", false)):
			active[_id(m)] = true
	var reached: Dictionary = {}
	var rounds := 0
	while true:
		rounds += 1
		reached = LayoutValidator.reachable(l, start, _overrides(l, puzzle, active))
		var changed := _activate(l, puzzle, reached, active)
		if not changed or rounds > 512:
			break
	return {"reached": reached, "active": active}


## The extra's cell was reached and, if it is hidden, this hero can reveal it.
static func collectable(_l: LevelLayout, puzzle: Dictionary, extra: Dictionary, solved: Dictionary) -> bool:
	var c := LayoutValidator.cell_of(extra)
	if c.x < 0:
		return false
	var reached: Dictionary = solved.get("reached", {})
	if not reached.has(c):
		return false
	return not bool(extra.get("hidden", false)) or bool(puzzle.get("reveal", false))


static func _id(m: Variant) -> String:
	return str((m as Dictionary).get("id", ""))


static func _sources(puzzle: Dictionary) -> Dictionary:
	var s: Variant = puzzle.get("sources", {})
	return s if s is Dictionary else {}


## Cell overrides for LayoutValidator.reachable given what is active so far.
static func _overrides(l: LevelLayout, puzzle: Dictionary, active: Dictionary) -> Dictionary:
	var o: Dictionary = {}
	var reveal := bool(puzzle.get("reveal", false))
	for m in l.markers_of("hidden"):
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
	for m in l.markers_of("barrier"):
		if not active.has(_id(m)):
			o[LayoutValidator.cell_of(m)] = {}
	return o


## One activation pass. Returns true when anything new became active.
static func _activate(l: LevelLayout, puzzle: Dictionary, reached: Dictionary, active: Dictionary) -> bool:
	var changed := false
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
			if sources.has(src) and _in_range(reached, c, float(sources[src])):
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
	for m in l.markers_of("brazier"):
		if active.has(_id(m)) and _near(reached, LayoutValidator.cell_of(m)):
			fire_reached = true
	for m in l.markers_of("brazier"):
		if active.has(_id(m)):
			continue
		var c := LayoutValidator.cell_of(m)
		var ok := can_ignite and _in_range(reached, c, ignite_range)
		if not ok:
			ok = _near(reached, c) and torch_reached and fire_reached
		if ok:
			active[_id(m)] = true
			changed = true
	# Seed spots: only a slingshot seed grows them.
	for m in l.markers_of("seed_spot"):
		if active.has(_id(m)) or not sources.has("shot"):
			continue
		if _in_range(reached, LayoutValidator.cell_of(m), float(sources["shot"])):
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
			ok = _in_range(reached, c, ignite_range)
		if ok:
			active[_id(m)] = true
			changed = true
	# Gates: open per mode over the sources linked to them.
	for m in l.markers_of("gate"):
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


## Some reached cell lies within `r` cells (Euclidean, centre to centre) of `c`.
static func _in_range(reached: Dictionary, c: Vector2i, r: float) -> bool:
	if r <= 0.0:
		return false
	for k in reached:
		if Vector2(k - c).length() <= r + 0.0001:
			return true
	return false


## `c` is reached or 4-adjacent to a reached cell.
static func _near(reached: Dictionary, c: Vector2i) -> bool:
	return reached.has(c) or _adjacent(reached, c)


static func _adjacent(reached: Dictionary, c: Vector2i) -> bool:
	for d in LayoutValidator.NEIGHBOURS:
		if reached.has(c + d):
			return true
	return false
