class_name Kit
extends RefCounted
## Placeholder piece factory. Meshes and shapes are shared per (piece, cell) so MultiMesh
## instances and collision shapes can reuse them. Every mesh is centred on its cell in X/Z.

const FLOOR_THICKNESS: float = 0.4
const WALL_HEIGHT: float = LevelLayout.WALL_HEIGHT
const CRAWL_CEILING: float = 0.9
const CRAWL_SLAB: float = 0.2
const RAMP_RISE: float = 1.0
## Unit-height ladder segment: rungs per level.
const RUNGS_PER_LEVEL: int = 4

## Bridge planks: the walking surface sits at the cell's `h`.
const BRIDGE_THICKNESS: float = 0.2
## Water surface below the cell's `h`.
const WATER_DROP: float = 0.3

const COLORS: Dictionary = {
	"floor": "#3b4a3f",
	"wall": "#2c3340",
	"ramp": "#46584a",
	"ladder": "#7a5a3a",
	"crawl": "#3b4a3f",
	"bridge": "#6b4f33",
	"water": "#1d3b52",
	"path": "#5a5340",
	"tree_canopy": "#1f3a2a",
	"tree_trunk": "#3e2f22",
	"rock_face": "#4a4a52",
	"stone_wall": "#4a4a52",
	"decor_rock": "#4a4a52",
	"decor_log": "#5a4630",
}

static var _meshes: Dictionary = {}
static var _shapes: Dictionary = {}
static var _models: Dictionary = {}

const MODEL_DIR := "res://assets/models/kaykit/"
## The forest night tint multiplied into the KayKit palettes (World 1's moonlit look).
const NIGHT_TINT := Color("#c8d0e0")


## A mesh from a KayKit glTF scene, `rel` under assets/models/kaykit/ (e.g.
## "halloween/fence.gltf", "dungeon/wall.gltf.glb"): the MeshInstance3D named `mesh_node`, or the
## first one. Its surfaces get Toon.textured(palette texture, `tint`). The node's own transform
## is not applied (callers place the mesh). Cached per (rel, mesh_node, tint); an unknown path or
## node returns null with no error, and callers fall back to their placeholder mesh.
static func model_mesh(rel: String, mesh_node := "", tint := NIGHT_TINT) -> Mesh:
	var key := "%s|%s|%s" % [rel, mesh_node, tint.to_html(true)]
	if _models.has(key):
		return _models[key]
	var path := MODEL_DIR + rel
	var out: Mesh = null
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			var found: MeshInstance3D = null
			for n in inst.find_children("*", "MeshInstance3D", true, false):
				if mesh_node == "" or str(n.name) == mesh_node:
					found = n as MeshInstance3D
					break
			if inst is MeshInstance3D and found == null and (mesh_node == "" or str(inst.name) == mesh_node):
				found = inst as MeshInstance3D
			var m: ArrayMesh = null
			if found != null and found.mesh is ArrayMesh:
				m = found.mesh.duplicate() as ArrayMesh
			if m != null:
				for i in m.get_surface_count():
					var src := found.get_active_material(i)
					var tex: Texture2D = null
					if src is BaseMaterial3D:
						tex = (src as BaseMaterial3D).albedo_texture
					m.surface_set_material(i, Toon.textured(tex, tint))
				out = m
			inst.free()
	_models[key] = out
	return out


## The local AABB height of a model mesh (0 for null): callers scale KayKit pieces to fit.
static func model_height(m: Mesh) -> float:
	return m.get_aabb().size.y if m != null else 0.0


static func color(piece: String) -> Color:
	return Color(str(COLORS.get(piece, "#808080")))


static func mesh(piece: String, cell: float) -> Mesh:
	var key := "%s|%s" % [piece, cell]
	if _meshes.has(key):
		return _meshes[key]
	var prim := _primitive(piece, cell)
	if prim != null:
		_meshes[key] = prim
		return prim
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
		"bridge":
			_add_bridge(st, half)
		"water":
			# A flat quad at y 0 (the builder places it WATER_DROP below the cell's h).
			_add_quad(st, Vector3(-half, 0.0, -half), Vector3(half, 0.0, -half),
					Vector3(half, 0.0, half), Vector3(-half, 0.0, half), Vector3(0, -1.0, 0))
		"rock_face":
			_meshes[key] = Crags.boulder(cell)
			return _meshes[key]
		"stone_wall", "earth_wall":
			_add_box(st, Vector3(-half, 0.0, -half), Vector3(half, WALL_HEIGHT, half))
		"pillar":
			# Unit-height column, scaled in Y per instance to fill from 0 up under a raised floor.
			var inset := half - 0.01
			_add_box(st, Vector3(-inset, 0.0, -inset), Vector3(inset, 1.0, inset))
		_:
			_add_box(st, Vector3(-half, 0.0, -half), Vector3(half, 1.0, half))
	var m: ArrayMesh = st.commit()
	_meshes[key] = m
	return m


## Scatter meshes (forest theme, decor) as shared primitives, or null for SurfaceTool pieces.
## Each is centred on its own middle: the builder lifts it by its half height.
static func _primitive(piece: String, _cell: float) -> Mesh:
	match piece:
		"tree_canopy":
			var c := SphereMesh.new()
			c.radius = 1.5
			c.height = TREE_CANOPY_H
			c.radial_segments = 7
			c.rings = 3
			return c
		"tree_trunk":
			var t := CylinderMesh.new()
			t.top_radius = 0.14
			t.bottom_radius = 0.18
			t.height = TREE_TRUNK_H
			t.radial_segments = 6
			t.rings = 1
			return t
		"decor_rock":
			var r := SphereMesh.new()
			r.radius = 0.5
			r.height = 0.7
			r.radial_segments = 7
			r.rings = 3
			return r
		"decor_log":
			var l := CylinderMesh.new()
			l.top_radius = 0.22
			l.bottom_radius = 0.22
			l.height = 1.6
			l.radial_segments = 7
			l.rings = 1
			return l
	return null


## Tree parts (forest theme): the round canopy sits on the trunk.
const TREE_TRUNK_H: float = 2.4
const TREE_CANOPY_H: float = 3.6


## A box whose four top corners are raised by `top_dy` (in the order -x-z, +x-z, +x+z, -x+z):
## the forest floor's jitter. Shared corners get the same offset from the caller.
static func add_jittered_box(st: SurfaceTool, lo: Vector3, hi: Vector3, top_dy: PackedFloat32Array) -> void:
	var dy := top_dy if top_dy.size() == 4 else PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var p := [
		Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z),
		Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, hi.y + dy[0], lo.z), Vector3(hi.x, hi.y + dy[1], lo.z),
		Vector3(hi.x, hi.y + dy[2], hi.z), Vector3(lo.x, hi.y + dy[3], hi.z),
	]
	var mid := (lo + hi) * 0.5
	_add_quad(st, p[0], p[1], p[2], p[3], mid)
	_add_quad(st, p[4], p[5], p[6], p[7], mid)
	_add_quad(st, p[0], p[1], p[5], p[4], mid)
	_add_quad(st, p[3], p[2], p[6], p[7], mid)
	_add_quad(st, p[0], p[3], p[7], p[4], mid)
	_add_quad(st, p[1], p[2], p[6], p[5], mid)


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
		"bridge":
			s = _box_shape(Vector3(cell, BRIDGE_THICKNESS, cell))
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


## Planks across the walking direction (Z) with a rope rail on each side (X), top at y 0.
static func _add_bridge(st: SurfaceTool, half: float) -> void:
	var planks := 5
	var step := (half * 2.0) / float(planks)
	for i in planks:
		var z0 := -half + step * float(i) + 0.04
		_add_box(st, Vector3(-half * 0.92, -BRIDGE_THICKNESS, z0), Vector3(half * 0.92, 0.0, z0 + step - 0.08))
	for side: float in [-1.0, 1.0]:
		var x := side * half * 0.88
		for zc: float in [-half + 0.1, half - 0.1]:
			_add_box(st, Vector3(x - 0.05, 0.0, zc - 0.05), Vector3(x + 0.05, 0.95, zc + 0.05))
		_add_box(st, Vector3(x - 0.025, 0.86, -half), Vector3(x + 0.025, 0.9, half))


static var _water_mat: ShaderMaterial = null

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_opaque;
uniform vec4 water_color : source_color = vec4(0.114, 0.231, 0.322, 0.85);
uniform vec2 scroll = vec2(0.035, 0.02);
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = world_pos.xz * 0.35 + TIME * scroll;
	float ripple = sin(uv.x * 6.2831) * sin(uv.y * 6.2831) * 0.5 + 0.5;
	ALBEDO = water_color.rgb + vec3(0.06, 0.08, 0.1) * ripple;
	ALPHA = water_color.a;
}
"""


## The translucent water surface (alpha 0.85) with a gentle world-space UV scroll.
static func water_material() -> ShaderMaterial:
	if _water_mat == null:
		var sh := Shader.new()
		sh.code = WATER_SHADER
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = sh
	return _water_mat
