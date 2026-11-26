class_name Kit
extends RefCounted
## Placeholder piece factory. Meshes and shapes are shared per (piece, cell) so MultiMesh
## instances and collision shapes can reuse them. Every mesh is centred on its cell in X/Z.

const FLOOR_THICKNESS: float = 0.4
const WALL_HEIGHT: float = 3.0
const CRAWL_CEILING: float = 0.9
const CRAWL_SLAB: float = 0.2
const RAMP_RISE: float = 1.0
## Unit-height ladder segment: rungs per level.
const RUNGS_PER_LEVEL: int = 4

const COLORS: Dictionary = {
	"floor": "#3b4a3f",
	"wall": "#2c3340",
	"ramp": "#46584a",
	"ladder": "#7a5a3a",
	"crawl": "#3b4a3f",
}

static var _meshes: Dictionary = {}
static var _shapes: Dictionary = {}


static func color(piece: String) -> Color:
	return Color(str(COLORS.get(piece, "#808080")))


static func mesh(piece: String, cell: float) -> Mesh:
	var key := "%s|%s" % [piece, cell]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := cell * 0.5
	match piece:
		"floor":
			_add_box(st, Vector3(-half, -FLOOR_THICKNESS, -half), Vector3(half, 0.0, half))
		"wall":
			_add_box(st, Vector3(-half, 0.0, -half), Vector3(half, WALL_HEIGHT, half))
		"ramp":
			_add_wedge(st, half)
		"ladder":
			_add_ladder(st, half)
		"crawl":
			_add_box(st, Vector3(-half, -FLOOR_THICKNESS, -half), Vector3(half, 0.0, half))
			_add_box(
				st,
				Vector3(-half, CRAWL_CEILING, -half),
				Vector3(half, CRAWL_CEILING + CRAWL_SLAB, half)
			)
		"pillar":
			# Unit-height column, scaled in Y per instance to fill from 0 up under a raised floor.
			var inset := half - 0.01
			_add_box(st, Vector3(-inset, 0.0, -inset), Vector3(inset, 1.0, inset))
		_:
			_add_box(st, Vector3(-half, 0.0, -half), Vector3(half, 1.0, half))
	var m: ArrayMesh = st.commit()
	_meshes[key] = m
	return m


## Collision shape centred on the cell footprint. Floor/wall boxes are centred on their own
## middle; the ramp wedge is in cell space (base at y 0, rising toward -Z).
static func shape(piece: String, cell: float) -> Shape3D:
	var key := "%s|%s" % [piece, cell]
	if _shapes.has(key):
		return _shapes[key]
	var s: Shape3D
	var half := cell * 0.5
	match piece:
		"wall":
			s = _box_shape(Vector3(cell, WALL_HEIGHT, cell))
		"ramp":
			var c := ConvexPolygonShape3D.new()
			c.points = PackedVector3Array([
				Vector3(-half, 0.0, -half), Vector3(half, 0.0, -half),
				Vector3(-half, RAMP_RISE, -half), Vector3(half, RAMP_RISE, -half),
				Vector3(-half, 0.0, half), Vector3(half, 0.0, half),
			])
			s = c
		"ladder":
			s = _box_shape(Vector3(cell * 0.8, 1.0, 0.1))
		"crawl_ceiling":
			s = _box_shape(Vector3(cell, CRAWL_SLAB, cell))
		_:
			s = _box_shape(Vector3(cell, FLOOR_THICKNESS, cell))
	_shapes[key] = s
	return s


static func _box_shape(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


## Adds one triangle; `inside` is a point inside the (convex) solid so the winding can be
## flipped to face outward (Godot front faces are clockwise).
static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	var centre := (a + b + c) / 3.0
	if n.dot(centre - inside) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)


static func _add_quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3
) -> void:
	_add_tri(st, a, b, c, inside)
	_add_tri(st, a, c, d, inside)


static func _add_box(st: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var p := [
		Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z),
		Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z),
		Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
	]
	var mid := (lo + hi) * 0.5
	_add_quad(st, p[0], p[1], p[2], p[3], mid) # bottom
	_add_quad(st, p[4], p[5], p[6], p[7], mid) # top
	_add_quad(st, p[0], p[1], p[5], p[4], mid) # north (-Z)
	_add_quad(st, p[3], p[2], p[6], p[7], mid) # south (+Z)
	_add_quad(st, p[0], p[3], p[7], p[4], mid) # west (-X)
	_add_quad(st, p[1], p[2], p[6], p[5], mid) # east (+X)


static func _add_wedge(st: SurfaceTool, half: float) -> void:
	var a := Vector3(-half, 0.0, -half) # low corners at the north edge, base level
	var b := Vector3(half, 0.0, -half)
	var c := Vector3(-half, RAMP_RISE, -half) # top edge on the north side
	var d := Vector3(half, RAMP_RISE, -half)
	var e := Vector3(-half, 0.0, half) # south edge, base level
	var f := Vector3(half, 0.0, half)
	var mid := Vector3(0.0, RAMP_RISE * 0.3, 0.0)
	_add_quad(st, a, b, f, e, mid) # bottom
	_add_quad(st, c, d, f, e, mid) # sloped top
	_add_quad(st, a, b, d, c, mid) # north face
	_add_tri(st, a, e, c, mid) # west side
	_add_tri(st, b, f, d, mid) # east side


## One level (1 m) of ladder on the north face: a back plate plus rungs.
static func _add_ladder(st: SurfaceTool, half: float) -> void:
	var z0 := -half
	_add_box(st, Vector3(-0.4, 0.0, z0), Vector3(0.4, 1.0, z0 + 0.04))
	for i in RUNGS_PER_LEVEL:
		var y := (float(i) + 0.5) / float(RUNGS_PER_LEVEL)
		_add_box(st, Vector3(-0.35, y - 0.025, z0), Vector3(0.35, y + 0.025, z0 + 0.14))
