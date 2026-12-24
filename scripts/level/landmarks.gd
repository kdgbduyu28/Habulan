class_name Landmarks
extends RefCounted
## Big set pieces that give a place its name: the balete, a stone well, an abandoned kalesa, an
## anito, ruins, a campfire, a beached bangka, bunting. Visual only; the solid ones stand on wall
## cells (LevelLayout.SOLID_DECOR), whose collision boxes stop the hero.

const STONE := Color("#7c7c86")
const STONE_DARK := Color("#55555f")
const WOOD := Color("#7a5a3a")
const WOOD_DARK := Color("#533c2a")
const FIRE := Color("#ffb347")

static var _meshes: Dictionary = {}


## The node for landmark marker `m`, centred on its own origin. `span` is its footprint in metres.
static func build(m: Dictionary, span: float, tint: Color) -> Node3D:
	var kind := str(m.get("type", ""))
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = mesh(kind, tint)
	n.add_child(mi)
	match kind:
		"balete":
			mi.scale = Vector3.ONE * (span / 4.0)
			n.add_child(_light(Vector3(0, 1.4, 0) * span / 4.0, Color("#9fe8c8"), 6.5, 0.7))
		"ruin", "kalesa":
			mi.scale = Vector3.ONE * (span / 4.0)
		"giant_mushroom", "crystals", "acorn", "slipper", "matchbox", "spool", "spoon", "stall", "duwende_house", "music_box", "gears":
			mi.scale = Vector3.ONE * (span / 4.0)
			match kind:
				"crystals":
					n.add_child(_light(Vector3(0, 1.6, 0) * span / 4.0, Color("#b98cff"), 7.0, 1.0))
				"giant_mushroom":
					n.add_child(_light(Vector3(0, 3.0, 0) * span / 4.0, Color("#ffb070"), 7.0, 0.8))
				"duwende_house":
					n.add_child(_light(Vector3(0, 1.7, 2.0) * span / 4.0, FIRE, 5.0, 0.9))
				"stall":
					n.add_child(_light(Vector3(0, 2.2, 1.0) * span / 4.0, FIRE, 4.5, 0.8))
		"campfire":
			for i in 3:
				var flame := LevelBuilder.box_mesh(Vector3(0.24 - 0.06 * i, 0.4 + 0.12 * i, 0.24 - 0.06 * i),
						Vector3(0, 0.3 + 0.12 * i, 0), FIRE)
				flame.rotation.y = 0.6 * i
				flame.material_override = Toon.material([Color("#ff7a30"), FIRE, Color("#ffe08a")][i], false,
						[Color("#ff7a30"), FIRE, Color("#ffe08a")][i])
				n.add_child(flame)
			n.add_child(_light(Vector3(0, 0.9, 0), FIRE, 8.0, 1.6))
		"anito":
			n.add_child(_light(Vector3(0, 0.6, 0.9), FIRE, 4.0, 0.9))
		_:
			if WorldPacks.list("solid_decor").has(kind):
				mi.scale = Vector3.ONE * (span / 4.0)
	return n


static func _light(at: Vector3, col: Color, reach: float, energy: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = col
	o.omni_range = reach
	o.light_energy = energy
	o.position = at
	return o


static func mesh(kind: String, tint: Color) -> ArrayMesh:
	var key := "%s|%s" % [kind, tint.to_html(false)]
	if _meshes.has(key):
		return _meshes[key]
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	match kind:
		"balete":
			_balete(pen, rng)
		"well":
			_well(pen)
		"kalesa":
			_kalesa(pen)
		"anito":
			_anito(pen)
		"ruin":
			_ruin(pen, rng)
		"campfire":
			_campfire(pen, rng)
		"bangka":
			_bangka(pen)
		"bunting":
			_bunting(pen)
		_:
			if not WorldPacks.draw_landmark(pen, rng, kind):
				BurrowLook.draw_landmark(pen, rng, kind)
	var out := pen.commit(Flora.material(tint, 0.7 if kind == "crystals" else 0.0))
	_meshes[key] = out
	return out


## The strangler fig spirits live in: twisted trunks, hanging roots, a crown 11 m up. 4 m span.
static func _balete(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	var bark := Color("#6b5a4c")
	var dark := Color("#4b3f3a")
	for i in 11:
		var a := TAU * float(i) / 11.0
		var twist := a + 0.9
		var r := rng.randf_range(1.2, 1.6)
		pen.tube([
			Vector3(cos(a) * r * 1.25, -0.1, sin(a) * r * 1.25), Vector3(cos(a) * r * 0.75, 1.0, sin(a) * r * 0.75),
			Vector3(cos(a + 0.45) * 0.62, 3.0, sin(a + 0.45) * 0.62), Vector3(cos(twist) * 0.8, 5.4, sin(twist) * 0.8),
		], rng.randf_range(0.3, 0.42), 0.2, 5, bark if i % 2 == 0 else dark)
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		var tip := d * rng.randf_range(2.3, 3.3) + Vector3.UP * rng.randf_range(6.4, 7.6)
		pen.tube([d * 0.5 + Vector3.UP * 5.0, d * 1.5 + Vector3.UP * 6.1, tip], 0.28, 0.12, 5, bark)
		var c := rng.randf_range(1.7, 2.2)
		pen.blob(tip + Vector3.UP * 0.6, Vector3(c, c * 0.66, c), Color("#1f4034"), Color("#4f7f4a"), rng, 0.18, 0.4, 8, 5)
		for k in 3:  # aerial roots
			var at := d * rng.randf_range(1.5, 3.1) + Vector3(rng.randf_range(-0.5, 0.5), 6.0, rng.randf_range(-0.5, 0.5))
			var low := rng.randf_range(1.9, 3.6)
			pen.tube([at, at + Vector3(0.08, (low - 6.0) * 0.5, 0.05), Vector3(at.x, low, at.z)], 0.05, 0.02, 3, dark, 0.0, 0.6)
	pen.blob(Vector3(0, 8.6, 0), Vector3(2.8, 1.8, 2.8), Color("#24483a"), Color("#628f50"), rng, 0.16, 0.4, 9, 5)


static func _well(pen: MeshPen) -> void:
	for ring in 3:
		for i in 10:
			var a := TAU * (float(i) + 0.5 * float(ring % 2)) / 10.0
			pen.box(Vector3(cos(a) * 0.72, 0.16 + 0.3 * float(ring), sin(a) * 0.72), Vector3(0.44, 0.28, 0.24),
					STONE if (i + ring) % 3 else STONE_DARK, Basis(Vector3.UP, PI * 0.5 - a))
	pen.box(Vector3(0, 0.55, 0), Vector3(1.1, 0.02, 1.1), Color("#0e1a24"))
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.8, 1.1, 0), Vector3(0.12, 2.2, 0.12), WOOD_DARK)
		pen.quad(Vector3(-1.1, 2.2, s * 0.7), Vector3(1.1, 2.2, s * 0.7), Vector3(1.1, 2.75, 0), Vector3(-1.1, 2.75, 0),
				Vector3(0, 0.8, s * 0.6).normalized(), Color("#a08a52"))
	pen.tube([Vector3(-0.8, 1.9, 0), Vector3(0.8, 1.9, 0)], 0.06, 0.06, 5, WOOD)
	pen.tube([Vector3(0.1, 1.9, 0), Vector3(0.1, 1.15, 0)], 0.02, 0.02, 3, Color("#b8a47a"))
	pen.box(Vector3(0.1, 1.02, 0), Vector3(0.26, 0.28, 0.26), WOOD)


## A two-wheeled horse carriage with no horse, tipped on its shafts. 4 m span.
static func _kalesa(pen: MeshPen) -> void:
	var red := Color("#9a3d34")
	var gold := Color("#c79a4a")
	var tip := Basis(Vector3(1, 0, 0), deg_to_rad(13.0))
	pen.box(tip * Vector3(0, 1.15, 0), Vector3(1.3, 0.14, 1.5), WOOD, tip)
	pen.box(tip * Vector3(0, 1.6, -0.7), Vector3(1.3, 0.85, 0.1), red, tip)
	for s: float in [-1.0, 1.0]:
		pen.box(tip * Vector3(s * 0.63, 1.45, -0.15), Vector3(0.08, 0.6, 1.1), red, tip)
		pen.box(tip * Vector3(s * 0.63, 1.78, -0.15), Vector3(0.12, 0.07, 1.16), gold, tip)
		pen.tube([tip * Vector3(s * 0.55, 1.05, 0.6), tip * Vector3(s * 0.5, 0.75, 2.9)], 0.055, 0.045, 5, WOOD_DARK)
		pen.tube([tip * Vector3(s * 0.6, 1.9, -0.65), tip * Vector3(s * 0.6, 2.75, -0.4)], 0.04, 0.04, 4, WOOD_DARK)
		var hub := Vector3(s * 0.85, 0.85, 0)
		for k in 12:
			var a := TAU * float(k) / 12.0
			var b := TAU * float(k + 1) / 12.0
			pen.tube([hub + Vector3(0, cos(a), sin(a)) * 0.82, hub + Vector3(0, cos(b), sin(b)) * 0.82], 0.055, 0.055, 4, WOOD_DARK)
			if k % 2 == 0:
				pen.tube([hub, hub + Vector3(0, cos(a), sin(a)) * 0.8], 0.03, 0.03, 3, gold)
	pen.box(tip * Vector3(0, 1.38, -0.3), Vector3(1.1, 0.22, 0.6), Color("#5a4a3c"), tip)
	pen.box(tip * Vector3(0, 2.8, -0.1), Vector3(1.45, 0.1, 1.5), Color("#3c3440"), tip)
	pen.box(Vector3(1.3, 0.25, 1.2), Vector3(0.6, 0.5, 0.45), WOOD, Basis(Vector3.UP, 0.5))  # spilled crate


## A carved wooden ancestor on a stone step, with offerings.
static func _anito(pen: MeshPen) -> void:
	var wood := Color("#8a6844")
	pen.box(Vector3(0, 0.18, 0), Vector3(1.6, 0.36, 1.6), STONE_DARK)
	pen.box(Vector3(0, 0.48, -0.1), Vector3(1.15, 0.26, 1.1), STONE)
	pen.box(Vector3(0, 0.95, -0.15), Vector3(0.66, 0.7, 0.5), wood)
	pen.box(Vector3(0, 1.55, -0.15), Vector3(0.5, 0.6, 0.42), wood.darkened(0.1))
	pen.box(Vector3(0, 2.15, -0.12), Vector3(0.66, 0.68, 0.54), wood)
	pen.box(Vector3(0, 2.58, -0.12), Vector3(0.8, 0.16, 0.66), WOOD_DARK)
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.34, 1.45, 0.12), Vector3(0.16, 0.7, 0.2), wood.darkened(0.2), Basis(Vector3(1, 0, 0), -0.5))
		pen.box(Vector3(s * 0.15, 2.22, 0.16), Vector3(0.13, 0.09, 0.05), Color("#ffe9a8"))
		pen.box(Vector3(s * 0.5, 0.5, 0.55), Vector3(0.14, 0.24, 0.14), Color("#e8dfc8"))  # candles
	pen.box(Vector3(0, 2.18, 0.2), Vector3(0.1, 0.2, 0.12), wood.darkened(0.15))
	pen.box(Vector3(0, 1.95, 0.16), Vector3(0.3, 0.06, 0.05), WOOD_DARK)
	pen.tube([Vector3(-0.2, 0.38, 0.62), Vector3(0.2, 0.38, 0.62)], 0.16, 0.16, 7, Color("#a8703c"))


## A broken stone gateway from an older town. 4 m span.
static func _ruin(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	for s: float in [-1.0, 1.0]:
		var courses := 9 if s < 0.0 else 6
		for i in courses:
			var j := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
			pen.box(Vector3(s * 1.35, 0.25 + 0.48 * float(i), 0) + j, Vector3(0.95, 0.46, 0.95),
					STONE if rng.randf() < 0.6 else STONE_DARK, Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)))
	for i in 4:  # what is left of the arch
		var a := PI - 0.36 * float(i + 1)
		pen.box(Vector3(cos(a) * 1.35, 4.35 + sin(a) * 1.0, 0), Vector3(0.62, 0.5, 0.85), STONE, Basis(Vector3(0, 0, 1), a - PI * 0.5))
	for i in 7:
		var r := rng.randf_range(0.25, 0.55)
		pen.box(Vector3(rng.randf_range(-1.5, 1.7), r * 0.35, rng.randf_range(0.5, 1.7) * (1.0 if i % 2 else -1.0)),
				Vector3(r * 1.4, r, r), STONE_DARK if i % 2 else STONE, Basis.from_euler(Vector3(rng.randf(), rng.randf() * 3.0, rng.randf() * 0.5)))
	for i in 4:
		pen.blob(Vector3(-1.35 + rng.randf_range(-0.4, 0.4), 1.0 + float(i), 0.42), Vector3(0.36, 0.42, 0.18),
				Color("#2a4f3a"), Color("#5f8f4c"), rng, 0.2, 0.2, 6, 3)


static func _campfire(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var a := TAU * float(i) / 9.0
		pen.blob(Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), Vector3(0.17, 0.13, 0.17), STONE_DARK, STONE, rng, 0.2, 0.0, 5, 3)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		pen.tube([Vector3(cos(a) * 0.45, 0.06, sin(a) * 0.45), Vector3(0, 0.42, 0)], 0.07, 0.05, 5, WOOD_DARK)
	for s: float in [-1.0, 1.0]:  # a pot hung over the fire
		pen.tube([Vector3(s * 0.75, 0, 0), Vector3(s * 0.7, 1.25, 0)], 0.045, 0.035, 4, WOOD)
	pen.tube([Vector3(-0.8, 1.2, 0), Vector3(0.8, 1.2, 0)], 0.035, 0.035, 4, WOOD)
	pen.blob(Vector3(0, 0.92, 0), Vector3(0.2, 0.17, 0.2), Color("#26262c"), Color("#44444e"), rng, 0.0, 0.0, 8, 4)


## An outrigger canoe pulled onto the bank, along Z.
static func _bangka(pen: MeshPen) -> void:
	var hull := Color("#3f7a86")
	var prev: Array = []
	for i in 7:
		var t := float(i) / 6.0 * 2.0 - 1.0
		var w := 0.36 * (1.0 - t * t * 0.92)
		var y := 0.42 + 0.4 * t * t
		var keel := 0.06 + 0.42 * t * t * t * t
		var row := [Vector3(-w, y, t * 2.0), Vector3(0, keel, t * 2.0), Vector3(w, y, t * 2.0)]
		if i > 0:
			pen.quad(prev[0], prev[1], row[1], row[0], Vector3(-0.8, -0.3, 0).normalized(), hull)
			pen.quad(prev[1], prev[2], row[2], row[1], Vector3(0.8, -0.3, 0).normalized(), hull)
			pen.quad(prev[0], prev[2], row[2], row[0], Vector3.UP, WOOD_DARK)
		prev = row
	for z: float in [-0.8, 0.8]:
		pen.tube([Vector3(-1.2, 0.3, z), Vector3(0, 0.62, z), Vector3(1.2, 0.3, z)], 0.035, 0.035, 4, Color("#b89a5c"))
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(s * 1.2, 0.26, -1.5), Vector3(s * 1.2, 0.26, 1.5)], 0.05, 0.05, 5, Color("#c8ac6a"))
	pen.box(Vector3(0.1, 0.62, 0.1), Vector3(0.1, 0.04, 2.0), WOOD, Basis(Vector3.UP, 0.12))


## Fiesta flags left up after everyone fled: two poles 6 m apart, along X.
static func _bunting(pen: MeshPen) -> void:
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(s * 3.0, 0, 0), Vector3(s * 3.0, 3.7, 0)], 0.06, 0.045, 5, Color("#8a8f52"))
	var cols := [Color("#c84a3c"), Color("#e0b03c"), Color("#4f9a8a"), Color("#d8d0c0")]
	var n := 13
	var prev := Vector3(-3.0, 3.6, 0)
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var at := Vector3(-3.0 + 6.0 * t, 3.6 - 0.75 * sin(PI * t), 0)
		pen.tube([prev, at], 0.012, 0.012, 3, Color("#d8d0c0"))
		if i % 5 != 4:  # some have blown away
			var mid := (prev + at) * 0.5
			var col := Color(cols[i % 4], 1.0)
			pen.tri(prev.lerp(at, 0.12), prev.lerp(at, 0.88), mid + Vector3(0, -0.42, 0), Vector3.BACK, Vector3.BACK, Vector3.BACK,
					Color(col, 0.0), Color(col, 0.0), col)
		prev = at
