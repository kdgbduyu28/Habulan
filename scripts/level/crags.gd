class_name Crags
extends RefCounted
## Rock: the boulder that fills a cliff wall cell, the panels that face every drop, and the
## ring of hills beyond the map. All drawn with the level's ground material.

## How far below 0 a ravine's walls reach.
const RAVINE_DEPTH := 7.0
const COLS := 5
const ROWS := 5

static var _panel: ArrayMesh
static var _boulder: Dictionary = {}


## A cliff face 1 m tall (top at y 0, hanging down) and `cell` wide, looking toward +Z.
## Its left and right edges depend only on height, so neighbours join.
static func panel(cell: float) -> ArrayMesh:
	if _panel != null:
		return _panel
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var pts: Array = []
	for r in ROWS + 1:
		var row: Array = []
		var y := -float(r) / float(ROWS)
		var edge := 0.06 + 0.1 * absf(sin(float(r) * 2.1))
		for c in COLS + 1:
			var x := (float(c) / float(COLS) - 0.5) * cell
			var rim := c == 0 or c == COLS
			var out := edge if rim else rng.randf_range(0.02, 0.26)
			if r == 0:
				out = 0.06 if rim else rng.randf_range(0.02, 0.12)
			var dy := 0.0 if r == 0 or r == ROWS else rng.randf_range(-0.05, 0.05)
			row.append(Vector3(x, y + dy, out))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inside := Vector3(0, -0.5, -4.0)
	for r in ROWS:
		for c in COLS:
			Kit._add_quad(st, pts[r][c], pts[r][c + 1], pts[r + 1][c + 1], pts[r + 1][c], inside)
	for c in COLS:  # the lip back to the ground above
		var a: Vector3 = pts[0][c]
		var b: Vector3 = pts[0][c + 1]
		Kit._add_quad(st, a, b, Vector3(b.x, 0.0, -0.05), Vector3(a.x, 0.0, -0.05), Vector3(0, -3.0, 0))
	_panel = st.commit()
	return _panel


## A craggy block over one cell, Kit.WALL_HEIGHT tall, base at y 0.
static func boulder(cell: float) -> ArrayMesh:
	if _boulder.has(cell):
		return _boulder[cell]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var sides := 9
	# [height, radius]: wide base, a shelf, a broken crown.
	var rings := [[-0.2, 1.28], [0.8, 1.2], [1.5, 1.22], [2.1, 0.98], [2.75, 0.92], [3.2, 0.5]]
	var pts: Array = []
	for r in rings:
		var row: Array = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			var k := float(r[1]) * cell * 0.5 * rng.randf_range(0.88, 1.1)
			row.append(Vector3(cos(a) * k, float(r[0]) + rng.randf_range(-0.14, 0.14), sin(a) * k))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size() - 1:
		var mid := Vector3(0, (float(rings[r][0]) + float(rings[r + 1][0])) * 0.5, 0)
		for s in sides:
			var j := (s + 1) % sides
			Kit._add_quad(st, pts[r][s], pts[r][j], pts[r + 1][j], pts[r + 1][s], mid)
	var top: Array = pts[rings.size() - 1]
	for s in sides:
		Kit._add_tri(st, top[s], top[(s + 1) % sides], Vector3(0.1, 3.3, 0.0), Vector3(0, 2.0, 0))
	var out := st.commit()
	_boulder[cell] = out
	return out


## Every exposed drop as a Transform3D for panel(): raised floors above lower ground, banks above
## water, and anything beside a void.
static func faces(l: LevelLayout, hf: HeightField) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for row in l.depth:
		for col in l.width:
			var c := l.cell_at(col, row)
			var piece := str(c.get("piece", ""))
			if not piece in ["floor", "crawl", "ladder", "wall", "ramp"]:
				continue
			for d in LayoutValidator.NEIGHBOURS:
				var n := Vector2i(col, row) + d
				if n.x < 0 or n.y < 0 or n.x >= l.width or n.y >= l.depth:
					continue
				var to := l.cell_at(n.x, n.y)
				var tp := str(to.get("piece", ""))
				var top := float(LevelBuilder.floor_height(c))
				if piece == "wall":
					if hf == null:
						top = 0.0
					else:
						top = _edge_height(l, hf, col, row, d)
				var low := top
				match tp:
					"", "bridge":
						low = -RAVINE_DEPTH
					"water":
						low = float(int(to.get("h", 0))) - 1.2
					"floor", "crawl":
						if piece != "wall":
							low = float(LevelBuilder.floor_height(to))
				if top - low < 0.5:
					continue
				var centre := Vector3((float(col) + 0.5) * l.cell, top, (float(row) + 0.5) * l.cell)
				var dir := Vector3(float(d.x), 0.0, float(d.y))
				var turn := Basis(Vector3.UP, atan2(dir.x, dir.z))
				out.append(Transform3D(turn * Basis.from_scale(Vector3(1.0, top - low, 1.0)), centre + dir * l.cell * 0.5))
	return out


static func _edge_height(l: LevelLayout, hf: HeightField, col: int, row: int, d: Vector2i) -> float:
	var a := Vector2i(col, row)
	var b := a
	match d:
		Vector2i(1, 0):
			a = Vector2i(col + 1, row)
			b = Vector2i(col + 1, row + 1)
		Vector2i(-1, 0):
			b = Vector2i(col, row + 1)
		Vector2i(0, 1):
			a = Vector2i(col, row + 1)
			b = Vector2i(col + 1, row + 1)
		_:
			b = Vector2i(col + 1, row)
	return maxf(hf.corner_height(l, a.x, a.y), hf.corner_height(l, b.x, b.y))


const RING_OUT: PackedFloat32Array = [3.0, 14.0, 28.0, 48.0, 80.0]
const RING_UP: PackedFloat32Array = [-7.5, -4.5, -1.0, 2.5, 6.0]
const RING_STEPS := 56


## A point of the far hills: `ring` steps out, `k` of RING_STEPS round.
static func hill_point(l: LevelLayout, ring: int, k: int) -> Vector3:
	var w := float(l.width) * l.cell * 0.5
	var d := float(l.depth) * l.cell * 0.5
	var a := TAU * float(k % RING_STEPS) / float(RING_STEPS)
	var dir := Vector2(cos(a), sin(a))
	var e := RING_OUT[ring]
	var t := minf((w + e) / maxf(absf(dir.x), 0.001), (d + e) / maxf(absf(dir.y), 0.001))
	var rng := LevelBuilder.scatter_rng(l, k % RING_STEPS, ring, 900)
	var bump := rng.randf_range(-1.0, 1.0) * (0.6 + 0.9 * float(ring))
	return Vector3(w + dir.x * t, RING_UP[ring] + bump, d + dir.y * t)


static func far_hills(l: LevelLayout) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RING_OUT.size() - 1:
		for k in RING_STEPS:
			var a := hill_point(l, ring, k)
			var b := hill_point(l, ring, k + 1)
			var c := hill_point(l, ring + 1, k + 1)
			var d := hill_point(l, ring + 1, k)
			Kit._add_quad(st, a, b, c, d, (a + c) * 0.5 + Vector3.DOWN * 50.0)
	return st.commit()
