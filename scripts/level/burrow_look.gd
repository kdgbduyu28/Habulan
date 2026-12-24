class_name BurrowLook
extends RefCounted
## World 2's underground: giant mushrooms, roots as thick as trees and glowing crystals in place
## of the forest, a roof of woven roots, and timbered walls for the workshop. The mood says what
## grows where (`trees`, `under`, `floor`). Visual only and seeded.

const ROOF: Shader = preload("res://assets/shaders/burrow_roof.gdshader")
## Roof height over a cave with hills, and over a low timbered dungeon.
const CAVE_ROOF := 13.0
const ROOT := Color("#7a5a40")
const ROOT_DARK := Color("#54402f")
const SPORE := Color("#ffd98a")

## How much each plant shines on its own.
const GLOW := {
	"shroom_tall": 0.3, "shroom_fat": 0.32, "shroom_blue": 0.4, "crystal_spire": 0.75, "crystal_small": 0.8,
}
## Kinds that cast a shadow and are never range-culled.
const BIG: PackedStringArray = ["shroom_tall", "shroom_fat", "shroom_blue", "root_pillar", "root_bend", "crystal_spire"]

static var _timber: ArrayMesh = null


static func roof_material(mood: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROOF
	m.set_shader_parameter("earth", Moods.color(mood, "zenith").lightened(0.04))
	m.set_shader_parameter("root", Moods.color(mood, "dirt").darkened(0.45))
	return m


## The plants of one cave-wall cell beside the path: [[kind, Transform3D], ...].
static func wall_plants(l: LevelLayout, col: int, row: int, hf: HeightField) -> Array:
	var out: Array = []
	var mood := Moods.of(l)
	var rng := LevelBuilder.scatter_rng(l, col, row, 50)
	var ground := Vector3((float(col) + 0.5) * l.cell, LevelBuilder.wall_lift(l, hf, col, row), (float(row) + 0.5) * l.cell)
	if rng.randf() < 0.72:
		var at := ground + Vector3(rng.randf_range(-0.4, 0.4), -0.1, rng.randf_range(-0.4, 0.4))
		out.append([_pick(mood.get("trees", ["root_pillar"]), rng), LevelBuilder._stand(rng, at, rng.randf_range(0.75, 1.25))])
	var under: Array = mood.get("under", ["roots", "pebbles"])
	for i in 2:
		var a := rng.randf() * TAU
		var spot := ground + Vector3(cos(a), 0.0, sin(a)) * l.cell * rng.randf_range(0.3, 0.48)
		out.append([_pick(under, rng), LevelBuilder._stand(rng, spot, rng.randf_range(0.8, 1.4))])
	return out


static func _pick(kinds: Array, rng: RandomNumberGenerator) -> String:
	return str(kinds[rng.randi() % kinds.size()])


## Small growth on the floor, denser along the walls, and roots hanging from the roof.
static func scatter(l: LevelLayout, dense: bool, add: Callable) -> void:
	var bare := GroundCover.bare_cells(l)
	var kinds: Array = Moods.of(l).get("floor", ["pebbles"])
	for row in l.depth:
		for col in l.width:
			var c := l.cell_at(col, row)
			if str(c.get("piece", "")) != "floor":
				continue
			var rng := LevelBuilder.scatter_rng(l, col, row, 300)
			var y := float(int(c.get("h", 0)))
			if l.base_theme() == "burrow" and l.heightmap != "" and rng.randf() < 0.05:
				add.call("root_hang", LevelBuilder._stand(rng, l.world_pos(col, row, CAVE_ROOF - 0.2), rng.randf_range(0.8, 1.5)), 0.0)
			if bare.has(Vector2i(col, row)):
				continue
			var path := bool(c.get("path", false))
			var wall := GroundCover._touches(l, col, row, "wall")
			var n := (0 if path else 2) + (2 if wall else 0)
			if not dense:
				n = ceili(float(n) * 0.5)
			for i in n:
				var at := GroundCover._edge_spot(l, rng, col, row, y) if wall and rng.randf() < 0.7 \
						else GroundCover._spot(l, rng, col, row, y, path)
				add.call(_pick(kinds, rng), LevelBuilder._stand(rng, at, rng.randf_range(0.6, 1.2)), GroundCover.NEAR_RANGE)


## A timbered wall face looking toward +Z: posts, a beam and packed planks. 2 m wide, 3 m tall.
static func timber() -> ArrayMesh:
	if _timber != null:
		return _timber
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 5:
		var w := 0.38
		pen.box(Vector3(-0.8 + 0.4 * float(i), 1.35, 0.02), Vector3(w, 2.7, 0.08),
				Color("#6e5136").lerp(Color("#835f3c"), rng.randf()), Basis(Vector3(0, 0, 1), rng.randf_range(-0.015, 0.015)))
	pen.box(Vector3(-0.92, 1.5, 0.08), Vector3(0.2, 3.0, 0.2), Color("#4b3627"))
	pen.box(Vector3(0, 2.72, 0.1), Vector3(2.0, 0.26, 0.22), Color("#56402c"))
	pen.box(Vector3(0, 0.5, 0.08), Vector3(2.0, 0.12, 0.08), Color("#8f7440"))
	_timber = pen.commit(Flora.material(Color.WHITE))
	return _timber


# --- plants --------------------------------------------------------------------------------------

## Draws plant `kind` into `pen`; false for a kind that is not from World 2.
static func draw(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"shroom_tall":
			mushroom(pen, rng, Vector3.ZERO, 3.9, 1.7, Color("#a8432e"), Color("#e8764a"))
			mushroom(pen, rng, Vector3(0.9, 0, 0.5), 1.6, 0.7, Color("#a8432e"), Color("#e8764a"))
		"shroom_fat":
			mushroom(pen, rng, Vector3.ZERO, 1.7, 1.25, Color("#b0702c"), Color("#f0b85a"))
			mushroom(pen, rng, Vector3(-0.9, 0, 0.4), 0.8, 0.5, Color("#b0702c"), Color("#f0b85a"))
		"shroom_blue":
			mushroom(pen, rng, Vector3.ZERO, 3.0, 1.35, Color("#1f7f84"), Color("#7ff0dc"))
			mushroom(pen, rng, Vector3(0.7, 0, -0.6), 1.5, 0.75, Color("#2a6f94"), Color("#86d8f4"))
			mushroom(pen, rng, Vector3(-0.8, 0, -0.2), 0.9, 0.45, Color("#1f7f84"), Color("#7ff0dc"))
		"root_pillar":
			for i in 3:
				var a := TAU * float(i) / 3.0 + 0.3
				var d := Vector3(cos(a), 0, sin(a))
				pen.tube([d * 1.25 + Vector3(0, -0.2, 0), d * 0.55 + Vector3(0, 1.3, 0), d.rotated(Vector3.UP, 0.7) * 0.35 + Vector3(0, 4.6, 0),
						d.rotated(Vector3.UP, 1.6) * 0.6 + Vector3(0, 9.0, 0), d.rotated(Vector3.UP, 1.9) * 1.3 + Vector3(0, 13.5, 0)],
						0.5, 0.34, 6, ROOT if i else ROOT_DARK)
		"root_bend":
			for i in 2:
				var s := 1.0 if i else -0.7
				pen.tube([Vector3(-1.5 * s, -0.3, 0.3 * s), Vector3(-0.9 * s, 1.5, 0), Vector3(0.1, 2.3 - 0.5 * float(i), 0.1), Vector3(1.0 * s, 1.3, -0.2), Vector3(1.4 * s, -0.3, -0.5)],
						0.32, 0.2, 6, ROOT if i else ROOT_DARK)
		"root_hang":
			for i in 4:
				var a := TAU * float(i) / 4.0 + rng.randf()
				var at := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.2, 0.9)
				var low := rng.randf_range(2.0, 4.2)
				pen.tube([at + Vector3(0, 0.4, 0), at * 0.8 + Vector3(0.1, -low * 0.5, 0), at * 0.6 + Vector3(0, -low, 0.1)], 0.13, 0.03, 4, ROOT_DARK, 0.0, 0.4)
		"crystal_spire":
			for i in 6:
				var a := TAU * float(i) / 6.0 + rng.randf() * 0.5
				var tilt := 0.0 if i == 0 else rng.randf_range(0.25, 0.6)
				var up := Vector3(cos(a) * tilt, 1.0, sin(a) * tilt).normalized()
				crystal(pen, Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else 0.35), up,
						2.5 if i == 0 else rng.randf_range(0.9, 1.7), 0.32 if i == 0 else 0.2, i % 3)
		"crystal_small":
			for i in 4:
				var a := TAU * float(i) / 4.0 + rng.randf()
				crystal(pen, Vector3(cos(a), 0, sin(a)) * 0.14, Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5).normalized(),
						rng.randf_range(0.22, 0.5), 0.07, i % 3)
		"scraps":
			for i in 5:
				var at := Vector3(rng.randf_range(-0.5, 0.5), 0.05, rng.randf_range(-0.5, 0.5))
				if i % 2:
					gear(pen, at, 0.16, 0.05, 7, Color("#8a8f96"), Basis(Vector3.UP, rng.randf() * 3.0))
				else:
					pen.box(at, Vector3(0.4, 0.05, 0.12), Color("#8a6a44"), Basis(Vector3.UP, rng.randf() * TAU))
		_:
			return false
	return true


## A spotted mushroom `h` tall with a cap of radius `r`: gills below, dome above.
static func mushroom(pen: MeshPen, rng: RandomNumberGenerator, at: Vector3, h: float, r: float, low: Color, high: Color) -> void:
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)) * h
	pen.tube([at + Vector3(0, -0.1, 0), at + lean * 0.3 + Vector3(0, h * 0.5, 0), at + lean + Vector3(0, h, 0)], r * 0.3, r * 0.17, 7, Color("#e6d3b2"))
	var top := at + lean + Vector3(0, h, 0)
	var rings := [[0.0, 0.1], [1.0, -0.06], [0.94, 0.12], [0.7, 0.36], [0.36, 0.52], [0.0, 0.57]]
	var segs := 9
	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		for s in segs:
			var u := TAU * float(s) / float(segs)
			var v := TAU * float(s + 1) / float(segs)
			var p := [_rim(top, u, a, r), _rim(top, v, a, r), _rim(top, v, b, r), _rim(top, u, b, r)]
			var mid := (u + v) * 0.5
			var n := Vector3(cos(mid) * 0.25, -1.0, sin(mid) * 0.25) if k == 0 else Vector3(cos(mid) * (1.1 - 0.25 * float(k)), 0.3 * float(k), sin(mid) * (1.1 - 0.25 * float(k)))
			var col := Color("#f3dcae") if k == 0 else low.lerp(high, float(k) / 4.0)
			n = n.normalized()
			if a[0] > 0.0:
				pen.flat_tri(p[0], p[1], p[2], n, col)
			if b[0] > 0.0 or k == 0:
				pen.flat_tri(p[0], p[2], p[3], n, col)
	for i in 6:
		var a := TAU * float(i) / 6.0 + rng.randf()
		var out := rng.randf_range(0.3, 0.78)
		var y := sqrt(maxf(0.0, 1.0 - out * out)) * 0.56 + 0.02
		pen.blob(top + Vector3(cos(a) * out, y, sin(a) * out) * r, Vector3(0.13, 0.05, 0.13) * r, Color("#f7ead0"), Color("#fff8e4"), rng, 0.05, 0.0, 5, 3)


static func _rim(top: Vector3, a: float, ring: Array, r: float) -> Vector3:
	return top + Vector3(cos(a) * float(ring[0]), float(ring[1]), sin(a) * float(ring[0])) * r


## A six-sided pointed crystal from `at` along `up`.
static func crystal(pen: MeshPen, at: Vector3, up: Vector3, h: float, r: float, shade := 0) -> void:
	var cols := [Color("#7a4fd0"), Color("#b98cff"), Color("#e2c8ff")]
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var fwd := side.cross(up)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var b := TAU * float(i + 1) / 6.0
		var da := side * cos(a) + fwd * sin(a)
		var db := side * cos(b) + fwd * sin(b)
		var n := (da + db).normalized()
		var c: Color = cols[(i + shade) % 3]
		pen.quad(at + da * r * 0.7, at + db * r * 0.7, at + db * r + up * h * 0.72, at + da * r + up * h * 0.72, n, c)
		pen.flat_tri(at + da * r + up * h * 0.72, at + db * r + up * h * 0.72, at + up * h, (n + up).normalized(), c.lightened(0.15))


## A flat cog of radius `r`, `thick` deep, its axle along local Y turned by `turn`.
static func gear(pen: MeshPen, at: Vector3, r: float, thick: float, teeth: int, col: Color, turn := Basis.IDENTITY) -> void:
	for i in teeth:
		var a := TAU * float(i) / float(teeth)
		var b := TAU * float(i + 1) / float(teeth)
		var pa := Vector3(cos(a), 0, sin(a)) * r * 0.82
		var pb := Vector3(cos(b), 0, sin(b)) * r * 0.82
		var u := Vector3.UP * thick * 0.5
		pen.flat_tri(at + turn * u, at + turn * (pa + u), at + turn * (pb + u), turn * Vector3.UP, col)
		pen.flat_tri(at - turn * u, at + turn * (pa - u), at + turn * (pb - u), turn * Vector3.DOWN, col.darkened(0.2))
		pen.quad(at + turn * (pa - u), at + turn * (pb - u), at + turn * (pb + u), at + turn * (pa + u), turn * (pa + pb).normalized(), col.darkened(0.3))
		pen.box(at + turn * (Vector3(cos(a), 0, sin(a)) * r * 0.9), Vector3(r * 0.26, thick, r * 0.26), col.darkened(0.1), turn * Basis(Vector3.UP, -a))
	pen.box(at, Vector3(r * 0.4, thick * 1.5, r * 0.4), col.darkened(0.4), turn)


# --- big props (Landmarks) -----------------------------------------------------------------------

## The set pieces of World 2, 4 m across at scale 1: things people lose, seen by someone small.
static func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> void:
	var wood := Color("#8a6442")
	match kind:
		"giant_mushroom":
			mushroom(pen, rng, Vector3.ZERO, 4.6, 2.5, Color("#a8432e"), Color("#ef8250"))
			mushroom(pen, rng, Vector3(1.4, 0, 0.9), 1.9, 0.9, Color("#a8432e"), Color("#ef8250"))
			mushroom(pen, rng, Vector3(-1.3, 0, 1.0), 1.2, 0.6, Color("#b0702c"), Color("#f0b85a"))
		"crystals":
			for i in 9:
				var a := TAU * float(i) / 9.0
				var t := 0.0 if i == 0 else rng.randf_range(0.2, 0.6)
				crystal(pen, Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else rng.randf_range(0.5, 1.2)),
						Vector3(cos(a) * t, 1, sin(a) * t).normalized(), 4.2 if i == 0 else rng.randf_range(1.2, 2.8), 0.6 if i == 0 else 0.34, i % 3)
		"acorn":
			pen.blob(Vector3(0, 1.5, 0), Vector3(1.35, 1.7, 1.35), Color("#8a5a2c"), Color("#c98d48"), rng, 0.02, 0.0, 12, 7)
			pen.blob(Vector3(0, 2.6, 0), Vector3(1.6, 0.75, 1.6), Color("#5b4028"), Color("#8a6844"), rng, 0.08, 0.0, 12, 5)
			pen.tube([Vector3(0, 3.2, 0), Vector3(0.15, 3.9, 0.05)], 0.16, 0.12, 6, Color("#5b4028"))
		"slipper":
			_slipper(pen)
		"matchbox":
			pen.box(Vector3(0, 0.8, 0), Vector3(3.6, 1.5, 2.3), Color("#c9543a"))
			pen.box(Vector3(0.35, 0.8, 0), Vector3(3.7, 1.3, 2.1), Color("#d9c39a"))
			pen.box(Vector3(-0.1, 1.57, 0), Vector3(2.4, 0.04, 1.6), Color("#f0dfb4"))
			pen.box(Vector3(-0.1, 1.6, 0), Vector3(1.0, 0.03, 1.0), Color("#e0a526"), Basis(Vector3.UP, 0.78))
			for i in 3:
				var at := Vector3(1.4 - 0.4 * float(i), 0.12, 1.5 + 0.12 * float(i))
				var b := Basis(Vector3.UP, 0.3 * float(i) - 0.2)
				pen.box(at, Vector3(2.2, 0.16, 0.16), Color("#e2c894"), b)
				pen.blob(at + b * Vector3(1.15, 0, 0), Vector3(0.22, 0.16, 0.16), Color("#7a2018"), Color("#d8402c"), rng, 0.05, 0.0, 6, 4)
		"spool":
			for y: float in [0.2, 3.0]:
				_drum(pen, y, 1.5, 0.4, wood)
			_drum(pen, 1.6, 1.15, 2.4, Color("#c8372d"))
			for i in 6:
				_drum(pen, 0.65 + 0.38 * float(i), 1.19, 0.08, Color("#8f2620"))
			pen.tube([Vector3(1.1, 0.7, 0.4), Vector3(1.7, 0.3, 0.9), Vector3(1.9, 0.05, 1.8)], 0.06, 0.05, 4, Color("#c8372d"))
		"spoon":
			var steel := Color("#aeb6c0")
			pen.blob(Vector3(0, 0.35, 1.3), Vector3(0.75, 0.3, 1.0), steel.darkened(0.3), steel, rng, 0.0, 0.0, 12, 5)
			pen.tube([Vector3(0, 0.45, 0.5), Vector3(0, 0.75, -0.6), Vector3(0, 0.6, -1.9)], 0.14, 0.22, 6, steel)
		"button":
			_drum(pen, 0.06, 1.0, 0.12, Color("#3f7a86"))
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.78
				pen.box(Vector3(cos(a) * 0.32, 0.125, sin(a) * 0.32), Vector3(0.2, 0.02, 0.2), Color("#1a2a30"))
		"stall":
			for x: float in [-1.6, 1.6]:
				for z: float in [-1.0, 1.0]:
					pen.box(Vector3(x, 1.5, z), Vector3(0.16, 3.0, 0.16), wood.darkened(0.3))
			pen.box(Vector3(0, 0.85, 0.7), Vector3(3.4, 0.14, 1.1), wood)
			pen.box(Vector3(0, 0.45, 0.75), Vector3(3.3, 0.7, 0.9), wood.darkened(0.2))
			for i in 8:
				var x := -1.75 + 0.5 * float(i)
				pen.quad(Vector3(x, 2.8, 1.7), Vector3(x + 0.5, 2.8, 1.7), Vector3(x + 0.5, 3.5, -1.2), Vector3(x, 3.5, -1.2),
						Vector3(0, 1, 0.24).normalized(), Color("#c8372d") if i % 2 else Color("#f0dfb4"))
			for i in 6:
				pen.blob(Vector3(-1.3 + 0.52 * float(i), 1.1, 0.7), Vector3(0.2, 0.2, 0.2), Color("#7a3a2a"),
						[Color("#e0a526"), Color("#e8764a"), Color("#7ff0dc")][i % 3], rng, 0.1, 0.0, 6, 4)
		"duwende_house":
			mushroom(pen, rng, Vector3(0, 0.4, 0), 2.3, 2.3, Color("#8f3a2a"), Color("#d86a44"))
			_drum(pen, 1.35, 1.35, 2.7, Color("#e6d3b2"))
			pen.box(Vector3(0, 0.75, 1.33), Vector3(0.85, 1.4, 0.16), Color("#5b3a26"))
			pen.box(Vector3(0, 1.5, 1.33), Vector3(1.05, 0.14, 0.24), wood)
			pen.blob(Vector3(0.28, 0.75, 1.43), Vector3(0.07, 0.07, 0.07), Color("#e0a526"), Color("#ffe08a"), rng, 0.0, 0.0, 6, 4)
			for s: float in [-1.0, 1.0]:
				pen.box(Vector3(s * 0.86, 1.65, 1.02), Vector3(0.46, 0.46, 0.14), Color("#ffce6a"), Basis(Vector3.UP, s * 0.7))
				pen.box(Vector3(s * 0.88, 1.65, 1.05), Vector3(0.08, 0.5, 0.18), wood, Basis(Vector3.UP, s * 0.7))
			pen.tube([Vector3(0.9, 3.3, -0.6), Vector3(0.95, 4.2, -0.6)], 0.2, 0.18, 7, Color("#6d6d76"))
		"root_arch":  # legs 3 m either side of the middle, along X
			for i in 3:
				var z := -0.6 + 0.6 * float(i)
				var up := 4.6 + 0.4 * float(i % 2)
				pen.tube([Vector3(-3.6, -0.3, z * 1.6), Vector3(-3.0, 2.2, z), Vector3(-1.6, up - 0.4, z * 0.6), Vector3(0.2, up, -z * 0.4),
						Vector3(1.8, up - 0.5, z * 0.5), Vector3(3.1, 2.0, z * 0.9), Vector3(3.6, -0.3, z * 1.7)], 0.5, 0.42, 7, ROOT if i % 2 else ROOT_DARK)
			for i in 9:
				var x := -2.2 + 0.55 * float(i)
				pen.tube([Vector3(x, 4.6, 0.2), Vector3(x + 0.1, 3.9, 0.25), Vector3(x, 3.2 + 0.3 * float(i % 3), 0.2)], 0.06, 0.02, 3, ROOT_DARK, 0.0, 0.5)
			mushroom(pen, rng, Vector3(-2.4, 3.4, 0.7), 0.4, 0.4, Color("#b0702c"), Color("#f0b85a"))
			mushroom(pen, rng, Vector3(2.5, 3.1, 0.7), 0.5, 0.5, Color("#b0702c"), Color("#f0b85a"))
		"music_box":
			pen.box(Vector3(0, 0.9, 0), Vector3(3.2, 1.7, 2.4), Color("#7a3f4a"))
			pen.box(Vector3(0, 0.12, 0), Vector3(3.5, 0.24, 2.7), Color("#c79a4a"))
			pen.box(Vector3(0, 2.3, -1.45), Vector3(3.2, 1.7, 0.2), Color("#8f4d58"), Basis(Vector3(1, 0, 0), -0.25))
			pen.tube([Vector3(-0.9, 1.9, 0.1), Vector3(0.9, 1.9, 0.1)], 0.36, 0.36, 12, Color("#d8a94c"))
			gear(pen, Vector3(1.8, 1.0, 0.2), 0.6, 0.14, 9, Color("#c79a4a"), Basis(Vector3(0, 0, 1), PI * 0.5))
			for i in 9:
				pen.box(Vector3(-0.8 + 0.2 * float(i), 1.85, 0.75), Vector3(0.12, 0.05, 0.7), Color("#c8ccd4"))
		"gears":
			gear(pen, Vector3(0, 1.75, 0), 1.7, 0.45, 13, Color("#a3763c"), Basis(Vector3(1, 0, 0), PI * 0.5))
			gear(pen, Vector3(1.3, 0.75, 0.55), 0.95, 0.35, 9, Color("#8a8f96"), Basis(Vector3(1, 0, 0), PI * 0.5))
			gear(pen, Vector3(-1.4, 0.35, 0.7), 0.8, 0.3, 9, Color("#6d6d76"), Basis(Vector3(0.2, 0, 1).normalized(), 0.3))


## A stub of a cylinder standing on Y: its middle at `y`, `h` tall.
static func _drum(pen: MeshPen, y: float, r: float, h: float, col: Color) -> void:
	var n := 14
	for i in n:
		var a := TAU * float(i) / float(n)
		var b := TAU * float(i + 1) / float(n)
		var pa := Vector3(cos(a) * r, 0, sin(a) * r)
		var pb := Vector3(cos(b) * r, 0, sin(b) * r)
		var t := Vector3(0, y + h * 0.5, 0)
		var u := Vector3(0, y - h * 0.5, 0)
		var mid := (pa + pb).normalized()
		pen.quad(pa + u, pb + u, pb + t, pa + t, mid, col.darkened(0.06 if i % 2 else 0.0))
		pen.flat_tri(t, pa + t, pb + t, Vector3.UP, col.lightened(0.08))


## A lost tsinelas, along Z.
static func _slipper(pen: MeshPen) -> void:
	var sole := Color("#3f7a86")
	var strap := Color("#e0b03c")
	var pts: Array = []
	for i in 18:
		var a := TAU * float(i) / 18.0
		var z := sin(a) * 2.0
		pts.append(Vector3(cos(a) * lerpf(0.72, 0.98, smoothstep(-1.5, 1.2, z)), 0.0, z))
	for i in 18:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 18]
		pen.flat_tri(Vector3(0, 0.45, 0), a + Vector3(0, 0.45, 0), b + Vector3(0, 0.45, 0), Vector3.UP, sole.lightened(0.12))
		pen.quad(a, b, b + Vector3(0, 0.45, 0), a + Vector3(0, 0.45, 0), (a + b).normalized(), sole.darkened(0.25))
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(0, 0.45, 1.2), Vector3(s * 0.35, 1.05, 0.7), Vector3(s * 0.75, 0.9, -0.1), Vector3(s * 0.85, 0.4, -0.5)], 0.13, 0.13, 6, strap)
