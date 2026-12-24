class_name GroundCover
extends RefCounted
## Grass, ferns, litter, reeds and lily pads over a forest level. Visual only and seeded, and
## kept off every cell that holds something the player must see (enemies aside: they move).

## Marker types whose cell stays bare.
const KEEP_CLEAR: PackedStringArray = [
	"start", "checkpoint", "exit", "block", "plate", "gate", "barrier", "brazier", "torch", "switch",
	"lever", "extra", "seed_spot", "nest", "chest", "heart", "folklore", "key_item", "quest_item",
	"trap", "secret", "npc", "spirit_lantern_post", "campfire", "bangka", "hint",
	"bounce", "tool", "lift", "root_tunnel", "button",
]
## Distance (m) at which small plants stop drawing.
const NEAR_RANGE := 34.0


## Adds instances to `groups` through `add` (kind, Transform3D, range).
static func scatter(l: LevelLayout, dense: bool, add: Callable) -> void:
	var bare := bare_cells(l)
	for row in l.depth:
		for col in l.width:
			var c := l.cell_at(col, row)
			var piece := str(c.get("piece", ""))
			var here := Vector2i(col, row)
			if piece == "water":
				_water_cell(l, col, row, float(int(c.get("h", 0))) - Kit.WATER_DROP, add)
				continue
			if piece != "floor" or bare.has(here):
				continue
			_floor_cell(l, col, row, float(int(c.get("h", 0))), bool(c.get("path", false)), dense, add)


static func bare_cells(l: LevelLayout) -> Dictionary:
	var out: Dictionary = {}
	for type in KEEP_CLEAR:
		for m in l.markers_of(type):
			out[LayoutValidator.cell_of(m)] = true
	# Where a bounce lands, a lift arrives, belts run and gears roll.
	for type in ["bounce", "lift", "roller"]:
		for m in l.markers_of(type):
			out[LayoutValidator.to_cell(m)] = true
	for type in ["conveyor", "home"]:
		for m in l.markers_of(type):
			for c in LayoutValidator.marker_cells(m):
				out[c] = true
	return out


static func _floor_cell(l: LevelLayout, col: int, row: int, y: float, path: bool, dense: bool, add: Callable) -> void:
	var rng := LevelBuilder.scatter_rng(l, col, row, 300)
	var wood := _touches(l, col, row, "wall")
	var bank := _touches(l, col, row, "water")
	var trail := _trail_near(l, col, row)
	# Meadow patches: low-frequency noise decides where grass stands tall or thins out.
	var patch := sin(float(col) * 0.7 + float(l.scatter_seed % 7)) * cos(float(row) * 0.6) * 0.5 + 0.5
	var tufts := 1 if path else (3 if trail else 6)
	tufts += 3 if wood else 0
	if not dense:
		tufts = ceili(float(tufts) * 0.5)
	for i in tufts:
		var at := _spot(l, rng, col, row, y, path)
		var tall := not path and not trail and patch > 0.62 and rng.randf() < 0.6
		add.call("grass_tall" if tall else "grass", _place(rng, at, 0.8, 1.35), NEAR_RANGE)
	if wood and not path:
		for i in rng.randi_range(1, 2):
			add.call("fern" if rng.randf() < 0.6 else "gabi", _place(rng, _edge_spot(l, rng, col, row, y), 0.6, 1.0), NEAR_RANGE)
	if bank:
		for i in 2 if dense else 1:
			add.call("reeds", _place(rng, _bank_spot(l, rng, col, row, y), 0.7, 1.1), NEAR_RANGE)
	if rng.randf() < (0.35 if wood else 0.12):
		add.call("leaves", _place(rng, _spot(l, rng, col, row, y, false), 0.8, 1.3), NEAR_RANGE)
	if rng.randf() < (0.22 if path else 0.07):
		add.call("pebbles", _place(rng, _spot(l, rng, col, row, y, path), 0.7, 1.2), NEAR_RANGE)
	if not path and patch < 0.3 and rng.randf() < 0.3:
		add.call("flowers", _place(rng, _spot(l, rng, col, row, y, false), 0.8, 1.3), NEAR_RANGE)
	if wood and rng.randf() < 0.14:
		add.call("roots", _place(rng, _edge_spot(l, rng, col, row, y), 0.8, 1.2), NEAR_RANGE)
	if wood and l.mood == "deep_night" and rng.randf() < 0.22:
		add.call("mushrooms", _place(rng, _edge_spot(l, rng, col, row, y), 0.9, 1.5), NEAR_RANGE)


static func _water_cell(l: LevelLayout, col: int, row: int, y: float, add: Callable) -> void:
	var rng := LevelBuilder.scatter_rng(l, col, row, 301)
	var shore := false
	for d in LayoutValidator.NEIGHBOURS:
		shore = shore or str(l.cell_at(col + d.x, row + d.y).get("piece", "")) in ["floor", "wall"]
	if rng.randf() < (0.4 if shore else 0.05):
		add.call("lily", _place(rng, _spot(l, rng, col, row, y + 0.01, false), 0.8, 1.2), NEAR_RANGE)


static func _place(rng: RandomNumberGenerator, at: Vector3, low: float, high: float) -> Transform3D:
	var s := rng.randf_range(low, high)
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), at)


## A random spot in the cell; on a trail, its verges.
static func _spot(l: LevelLayout, rng: RandomNumberGenerator, col: int, row: int, y: float, verge: bool) -> Vector3:
	var x := rng.randf_range(-0.48, 0.48)
	var z := rng.randf_range(-0.48, 0.48)
	if verge:
		if rng.randf() < 0.5:
			x = 0.44 * signf(x)
		else:
			z = 0.44 * signf(z)
	return Vector3((float(col) + 0.5 + x) * l.cell, y, (float(row) + 0.5 + z) * l.cell)


## A spot against one of the cell's wall sides.
static func _edge_spot(l: LevelLayout, rng: RandomNumberGenerator, col: int, row: int, y: float) -> Vector3:
	return _side_spot(l, rng, col, row, y, "wall")


static func _bank_spot(l: LevelLayout, rng: RandomNumberGenerator, col: int, row: int, y: float) -> Vector3:
	return _side_spot(l, rng, col, row, y - 0.1, "water")


static func _side_spot(l: LevelLayout, rng: RandomNumberGenerator, col: int, row: int, y: float, piece: String) -> Vector3:
	var sides: Array[Vector2i] = []
	for d in LayoutValidator.NEIGHBOURS:
		if str(l.cell_at(col + d.x, row + d.y).get("piece", "")) == piece:
			sides.append(d)
	if sides.is_empty():
		return _spot(l, rng, col, row, y, false)
	var s := Vector2(sides[rng.randi() % sides.size()])
	var along := Vector2(-s.y, s.x) * rng.randf_range(-0.45, 0.45)
	var at := s * rng.randf_range(0.36, 0.5) + along
	return Vector3((float(col) + 0.5 + at.x) * l.cell, y, (float(row) + 0.5 + at.y) * l.cell)


static func _touches(l: LevelLayout, col: int, row: int, piece: String) -> bool:
	for d in LayoutValidator.NEIGHBOURS:
		if str(l.cell_at(col + d.x, row + d.y).get("piece", "")) == piece:
			return true
	return false


static func _trail_near(l: LevelLayout, col: int, row: int) -> bool:
	for d in LayoutValidator.NEIGHBOURS:
		if bool(l.cell_at(col + d.x, row + d.y).get("path", false)):
			return true
	return false
