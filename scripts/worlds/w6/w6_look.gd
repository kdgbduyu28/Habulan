class_name W6Look
extends RefCounted
## World 6's plants and set pieces: burnt trunks, black glass, ash grass with embers in it, and the
## broken monuments of a kingdom that wanted to be the only story left. Visual only and seeded.

const CHAR := Color("#2c2428")
const CHAR_HIGH := Color("#5a4a4c")
const ASH := Color("#8a8086")
const GLASS := Color("#2a2038")
const STONE := Color("#5c5266")
const STONE_DARK := Color("#3a3244")
const EMBER := Color("#ff7a30")
const VIOLET := Color("#c76bff")
const GOLD := Color("#b98a3c")
const CLOTH := Color("#7a1f3c")


## The stepped foot every carved thing here stands on.
static func plinth(pen: MeshPen, r: float, h: float) -> void:
	pen.box(Vector3(0, h * 0.25, 0), Vector3(r * 2.4, h * 0.5, r * 2.4), STONE_DARK)
	pen.box(Vector3(0, h * 0.75, 0), Vector3(r * 1.9, h * 0.5, r * 1.9), STONE)


## A tall split stone, for the seals.
static func stele(pen: MeshPen, col: Color) -> void:
	plinth(pen, 0.62, 0.4)
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(0.42 * s, 0.3, 0), Vector3(0.5 * s, 1.4, 0), Vector3(0.34 * s, 2.5, 0), Vector3(0.06 * s, 3.0, 0)], 0.2, 0.05, 5, col.lightened(0.12))
		pen.box(Vector3(0.36 * s, 0.75, 0), Vector3(0.24, 0.12, 0.5), GOLD)
	pen.box(Vector3(0, 0.55, 0), Vector3(0.62, 0.4, 0.36), col)


## The sign of seal `i` (0..5), hung in the split: each a different shape, not only a colour.
static func sigil(pen: MeshPen, i: int, tint: Color) -> void:
	var c := Vector3(0, 1.55, 0)
	match i:
		0:  # two crossed blades
			for s: float in [-1.0, 1.0]:
				pen.tube([c + Vector3(-0.3 * s, -0.42, 0), c + Vector3(0.3 * s, 0.46, 0)], 0.075, 0.02, 4, tint)
		1:  # four dots
			for k in 4:
				var a := TAU * (float(k) + 0.5) / 4.0
				pen.box(c + Vector3(cos(a), sin(a), 0) * 0.27, Vector3.ONE * 0.19, tint, Basis(Vector3.BACK, 0.785))
		2:  # a ring
			for k in 10:
				var a := TAU * float(k) / 10.0
				pen.box(c + Vector3(cos(a), sin(a), 0) * 0.33, Vector3(0.12, 0.23, 0.12), tint, Basis(Vector3.BACK, a))
		3:  # a scatter of sparks
			for k in 6:
				var a := TAU * float(k) / 6.0
				pen.tube([c + Vector3(cos(a), sin(a), 0) * 0.1, c + Vector3(cos(a), sin(a), 0) * (0.42 if k % 2 else 0.28)], 0.07, 0.0, 4, tint)
		4:  # a wave
			for k in 7:
				pen.box(c + Vector3(-0.36 + 0.12 * float(k), 0.2 * sin(float(k) * 1.6), 0), Vector3(0.12, 0.2, 0.12), tint)
		_:  # a turning cross
			for k in 4:
				var a := PI * 0.5 * float(k)
				pen.box(c + Vector3(cos(a), sin(a), 0) * 0.24, Vector3(0.42, 0.1, 0.1), tint, Basis(Vector3.BACK, a))
				pen.box(c + Vector3(cos(a), sin(a), 0) * 0.42 + Vector3(-sin(a), cos(a), 0) * 0.1, Vector3(0.1, 0.24, 0.1), tint, Basis(Vector3.BACK, a))


static func _trunk(pen: MeshPen, rng: RandomNumberGenerator, h: float, lean: float) -> void:
	var top := Vector3(lean, h, 0)
	pen.tube([Vector3(0, -0.2, 0), Vector3(lean * 0.3, h * 0.5, 0.08), top], 0.27, 0.07, 6, CHAR)
	for i in 4:
		var k := 0.45 + 0.14 * float(i)
		var a := rng.randf() * TAU
		var from := Vector3(lean * k * k, h * k, 0)
		var out := Vector3(cos(a), 0.55, sin(a)) * rng.randf_range(0.7, 1.3) * (1.2 - k * 0.6)
		pen.tube([from, from + out * 0.6, from + out + Vector3(0, 0.25, 0)], 0.09, 0.02, 4, CHAR_HIGH)
	pen.box(Vector3(lean * 0.2, h * 0.32, -0.2), Vector3(0.07, h * 0.2, 0.09), EMBER)  # still burning inside


static func draw(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"burnt_tree":
			_trunk(pen, rng, 4.6, 0.5)
		"burnt_tall":
			_trunk(pen, rng, 6.6, -0.7)
		"burnt_far":
			pen.tube([Vector3(0, -0.2, 0), Vector3(0.2, 3.6, 0)], 0.22, 0.04, 4, CHAR)
			pen.tube([Vector3(0.1, 1.9, 0), Vector3(0.9, 2.9, 0.2)], 0.09, 0.02, 3, CHAR)
			pen.tube([Vector3(0.12, 2.3, 0), Vector3(-0.6, 3.1, -0.2)], 0.08, 0.02, 3, CHAR)
		"obsidian":
			for i in 4:
				var a := TAU * float(i) / 4.0 + rng.randf()
				var h := 3.3 if i == 0 else rng.randf_range(1.1, 2.1)
				var at := Vector3.ZERO if i == 0 else Vector3(cos(a), 0, sin(a)) * 0.6
				pen.tube([at - Vector3.UP * 0.2, at + Vector3(cos(a) * 0.12, h * 0.6, sin(a) * 0.12), at + Vector3(cos(a), 0, sin(a)) * 0.35 + Vector3.UP * h], 0.46 if i == 0 else 0.32, 0.0, 5, GLASS.lerp(VIOLET, 0.1 * float(i)))
		"ash_grass":
			for i in 9:
				var a := rng.randf() * TAU
				pen.leaf(Vector3(cos(a), 0, sin(a)) * rng.randf() * 0.24, a, rng.randf_range(0.18, 0.32), 0.05, rng.randf_range(0.3, 0.62), 0.1, ASH.darkened(0.25 * rng.randf()), 2, 0.8)
			pen.box(Vector3(0.08, 0.34, 0.03), Vector3.ONE * 0.05, EMBER)
		"thorns":
			for i in 5:
				var a := TAU * float(i) / 5.0 + rng.randf() * 0.5
				var o := Vector3(cos(a), 0, sin(a))
				pen.tube([o * 0.1, o * 0.4 + Vector3.UP * 0.7, o * 0.95 + Vector3.UP * 0.35], 0.07, 0.01, 4, Color("#4a2a4c"))
				pen.tube([o * 0.42 + Vector3.UP * 0.68, o * 0.5 + Vector3.UP * 1.0], 0.04, 0.0, 3, Color("#8a4a86"))
		"cinders":
			for i in 5:
				var at := Vector3(rng.randf_range(-0.4, 0.4), 0.05, rng.randf_range(-0.4, 0.4))
				pen.box(at, Vector3.ONE * rng.randf_range(0.08, 0.17), CHAR_HIGH if i > 1 else EMBER, Basis(Vector3.UP, rng.randf() * 3.0))
		"bone_pile":
			for i in 4:
				var a := rng.randf() * TAU
				var o := Vector3(cos(a), 0, sin(a)) * 0.34
				pen.tube([-o + Vector3.UP * 0.06, o + Vector3.UP * (0.08 + 0.05 * float(i))], 0.045, 0.045, 4, Color("#b8aca8"))
		"dusk_bloom":  # the one flower that grows here, and it is trying
			for i in 3:
				var at := Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0.2, 0.36), rng.randf_range(-0.28, 0.28))
				pen.tube([at * Vector3(1, 0, 1), at], 0.014, 0.01, 3, Color("#6a7a5a"))
				pen.blob(at, Vector3(0.09, 0.07, 0.09), Color("#e8a8ff"), Color("#fff2ff"), rng, 0.1, 0.6, 6, 3)
		_:
			return false
	return true


static func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"fallen_king":  # a colossal head of the king, half sunk: his own statue did not last either
			pen.blob(Vector3(0, 1.5, 0), Vector3(1.5, 1.9, 1.35), STONE_DARK, STONE, rng, 0.05, 0.0, 10, 7)
			pen.box(Vector3(0.05, 1.75, 1.22), Vector3(1.5, 0.16, 0.3), VIOLET, Basis(Vector3.BACK, 0.12))
			for i in 5:
				var a := deg_to_rad(-70.0 + 35.0 * float(i))
				if i != 3:  # one horn has come off
					pen.tube([Vector3(sin(a) * 1.05, 2.9, cos(a) * 0.4), Vector3(sin(a) * 1.5, 3.7, cos(a) * 0.4), Vector3(sin(a) * 1.55, 4.4, 0.2)], 0.24, 0.0, 5, GOLD)
			pen.tube([Vector3(1.6, 0.1, 1.2), Vector3(2.3, 0.3, 0.8), Vector3(2.7, 0.25, 0.1)], 0.24, 0.0, 5, GOLD)
		"dark_gate":  # a horned arch to walk under
			for s: float in [-1.0, 1.0]:
				pen.box(Vector3(1.6 * s, 0.35, 0), Vector3(1.0, 0.7, 1.3), STONE_DARK)
				pen.tube([Vector3(1.6 * s, 0.5, 0), Vector3(1.65 * s, 2.4, 0), Vector3(1.2 * s, 4.0, 0)], 0.42, 0.3, 6, STONE)
				pen.tube([Vector3(1.3 * s, 3.8, 0), Vector3(2.3 * s, 4.7, 0), Vector3(2.2 * s, 5.8, 0)], 0.27, 0.0, 5, GOLD)
				pen.box(Vector3(1.6 * s, 1.6, 0.42), Vector3(0.14, 0.7, 0.08), VIOLET)
			pen.box(Vector3(0, 4.1, 0), Vector3(3.0, 0.5, 0.8), STONE_DARK)
		"war_banner":
			pen.tube([Vector3.ZERO, Vector3(0, 4.2, 0)], 0.08, 0.06, 5, CHAR)
			pen.box(Vector3(0, 4.0, 0), Vector3(1.5, 0.09, 0.09), CHAR)
			for i in 5:
				var tall: float = [2.0, 2.5, 2.1, 2.7, 1.7][i]
				pen.box(Vector3(-0.54 + 0.27 * float(i), 3.95 - tall * 0.5, 0.04 * sin(float(i) * 1.7)), Vector3(0.26, tall, 0.04), CLOTH.darkened(0.12 * float(i % 2)))
			pen.box(Vector3(0, 3.1, 0.08), Vector3(0.7, 0.14, 0.04), GOLD)
			for s: float in [-1.0, 1.0]:
				pen.box(Vector3(0.3 * s, 3.34, 0.08), Vector3(0.12, 0.5, 0.04), GOLD, Basis(Vector3.BACK, -0.3 * s))
		"barrack_tent":
			for s: float in [-1.0, 1.0]:
				pen.quad(Vector3(0, 2.7, -1.7), Vector3(0, 2.7, 1.7), Vector3(1.8 * s, 0, 1.9), Vector3(1.8 * s, 0, -1.9), Vector3(0.8 * s, 0.6, 0), CLOTH.lightened(0.12))
				pen.quad(Vector3(0, 2.7, 1.7), Vector3(0, 2.7, -1.7), Vector3(1.8 * s, 0, -1.9), Vector3(1.8 * s, 0, 1.9), Vector3(0.8 * s, 0.6, 0), CLOTH.lightened(0.12))
			for z: float in [-1.75, 1.75]:
				pen.tube([Vector3(0, 0, z), Vector3(0, 3.1, z)], 0.08, 0.05, 5, CHAR)
			pen.box(Vector3(0, 0.7, 1.72), Vector3(1.0, 1.4, 0.05), Color("#140c18"))
			pen.box(Vector3(0, 2.1, 1.75), Vector3(0.3, 0.3, 0.06), GOLD, Basis(Vector3.BACK, 0.785))
		"court_ring":  # the throne room's floor: a sun with its middle put out
			for r: float in [12.4, 7.2, 3.1]:
				for i in 48:
					var a := TAU * float(i) / 48.0
					pen.box(Vector3(cos(a) * r, 0.02, sin(a) * r), Vector3(0.34, 0.04, r * TAU / 48.0 + 0.05), Color("#c9a05a"), Basis(Vector3.UP, -a))
			for i in 16:
				var a := TAU * float(i) / 16.0
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-d.z, 0, d.x) * 0.55
				var up := Vector3.UP * 0.035
				var tip := d * (11.6 if i % 2 == 0 else 9.6) + up
				pen.quad(d * 7.7 - s + up, d * 7.7 + s + up, tip, tip, Vector3.DOWN * 20.0, Color("#9a86b4") if i % 2 else Color("#d8b070"))
			for i in 32:
				var a := TAU * float(i) / 32.0
				var b := TAU * float(i + 1) / 32.0
				var c := Vector3(0, 0.03, 0)
				pen.quad(c, Vector3(cos(a) * 3.0, 0.03, sin(a) * 3.0), Vector3(cos(b) * 3.0, 0.03, sin(b) * 3.0), c, Vector3.DOWN * 20.0, Color("#a48fc0") if i % 2 else Color("#9480b0"))
		"dark_throne":
			for i in 3:
				pen.box(Vector3(0, 0.2 + 0.36 * float(i), 0.1 * float(i)), Vector3(4.0 - 0.8 * float(i), 0.4, 3.2 - 0.6 * float(i)), STONE_DARK.lerp(STONE, 0.3 * float(i)))
			pen.box(Vector3(0, 1.7, -0.1), Vector3(1.4, 0.6, 1.2), GLASS)
			pen.box(Vector3(0, 3.0, -0.7), Vector3(1.5, 3.2, 0.3), GLASS)
			for i in 7:
				var a := deg_to_rad(-60.0 + 20.0 * float(i))
				pen.tube([Vector3(sin(a) * 0.7, 4.3, -0.7), Vector3(sin(a) * 1.7, 4.4 + cos(a) * 2.0, -0.8)], 0.17, 0.0, 5, GOLD if i % 2 else STONE)
			pen.box(Vector3(0, 3.6, -0.5), Vector3(0.18, 1.0, 0.08), VIOLET)
		"spirit_cage":  # where the spirit guides were kept
			plinth(pen, 0.8, 0.4)
			for i in 8:
				var a := TAU * float(i) / 8.0
				var o := Vector3(cos(a), 0, sin(a)) * 0.8
				if i != 1 and i != 2:  # two bars are bent: it can be opened
					pen.tube([o + Vector3.UP * 0.4, o * 1.1 + Vector3.UP * 1.5, Vector3.UP * 2.6], 0.055, 0.045, 4, CHAR_HIGH)
			pen.tube([Vector3(0, 2.5, 0), Vector3(0, 3.0, 0)], 0.09, 0.0, 5, GOLD)
		"chain_post":
			pen.box(Vector3(0, 1.2, 0), Vector3(0.5, 2.4, 0.5), STONE_DARK)
			pen.tube([Vector3(0, 2.4, 0), Vector3(0, 3.1, 0)], 0.24, 0.0, 4, GOLD)
			for i in 6:
				pen.box(Vector3(0.3 + 0.26 * float(i), 1.9 - 0.28 * float(i), 0), Vector3(0.24, 0.12 + 0.08 * float(i % 2), 0.2 - 0.08 * float(i % 2)), CHAR_HIGH, Basis(Vector3.BACK, -0.8))
		"citadel_far":  # the citadel itself, on the skyline
			for i in 5:
				var x := -1.5 + 0.75 * float(i)
				var h: float = [2.6, 4.2, 6.4, 4.7, 3.0][i]
				pen.box(Vector3(x, h * 0.5, 0), Vector3(0.7, h, 0.8), STONE_DARK.lerp(STONE, 0.15 * float(i % 2)))
				pen.tube([Vector3(x, h, 0), Vector3(x, h + 1.3, 0)], 0.45, 0.0, 4, GLASS)
				pen.box(Vector3(x, h * 0.72, 0.42), Vector3(0.12, 0.4, 0.05), VIOLET if i != 2 else EMBER)
		_:
			return false
	return true


## A brazier with a violet flame: this place's lamp.
static func dark_brazier() -> Node3D:
	var n := Node3D.new()
	var pen := MeshPen.new()
	plinth(pen, 0.36, 0.3)
	pen.tube([Vector3(0, 0.3, 0), Vector3(0, 1.1, 0)], 0.12, 0.1, 6, CHAR_HIGH)
	pen.tube([Vector3(0, 1.05, 0), Vector3(0, 1.4, 0)], 0.18, 0.42, 8, GOLD.darkened(0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	n.add_child(mi)
	var fp := MeshPen.new()
	for i in 5:
		var a := TAU * float(i) / 5.0
		fp.tube([Vector3(cos(a) * 0.2, 1.35, sin(a) * 0.2), Vector3(cos(a) * 0.12, 1.75, sin(a) * 0.12), Vector3(0, 2.0 + 0.1 * float(i % 2), 0)], 0.15, 0.0, 5, VIOLET.lightened(0.15 * float(i % 3)))
	var fl := MeshInstance3D.new()
	fl.mesh = fp.commit(Flora.material(Color.WHITE, 1.0))
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(fl)
	n.add_child(Landmarks._light(Vector3(0, 1.9, 0), VIOLET, 7.0, 1.4))
	return n
