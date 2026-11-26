class_name LayoutValidator
extends RefCounted
## Structural checks and reachability for a parsed LevelLayout. Pure: no nodes, no I/O.

const MUST_BE_WALKABLE: PackedStringArray = ["start", "checkpoint", "enemy", "block", "exit"]
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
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
	for link in l.links:
		for end in (link as Array):
			if (l.marker(str(end))).is_empty():
				out.append("link %s names unknown marker id '%s'" % [str(link), str(end)])
	if starts.size() == 1:
		var s: Vector2i = _cell_of(starts[0])
		if s.x >= 0 and l.is_walkable(s.x, s.y):
			var seen: Dictionary = reachable(l, s)
			for m in exits:
				var e: Vector2i = _cell_of(m)
				if e.x >= 0 and l.is_walkable(e.x, e.y) and not seen.has(e):
					out.append("exit unreachable: '%s' at [%d, %d] cannot be reached from the start"
							% [str((m as Dictionary).get("id", "")), e.x, e.y])
	return out


## Every cell reachable from `from` by 4-neighbour steps over walkable cells.
static func reachable(l: LevelLayout, from: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	if not l.is_walkable(from.x, from.y):
		return seen
	seen[from] = true
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var a: Dictionary = l.cell_at(cur.x, cur.y)
		for d in NEIGHBOURS:
			var nxt: Vector2i = cur + d
			if seen.has(nxt) or not l.is_walkable(nxt.x, nxt.y):
				continue
			if _can_step(a, l.cell_at(nxt.x, nxt.y)):
				seen[nxt] = true
				queue.append(nxt)
	return seen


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
