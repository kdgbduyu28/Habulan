class_name VillageLook
extends RefCounted
## World 5's plants and set pieces: a barrio of tiled stone houses gone under a lake. Visual only and
## seeded. Landmarks are drawn 4 m across at scale 1, facing +Z.

const STONE := Color("#8d99a3")
const STONE_DARK := Color("#5d6a76")
const TILE := Color("#b5634a")
const WOOD := Color("#6a5040")
const CAPIZ := Color("#ffe3a0")
const MOSS := Color("#4f8a70")


static func draw(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"drowned_tree":  # bare and silver, hung with weed
			pen.tube([Vector3(0, -0.2, 0), Vector3(0.15, 1.6, 0.05), Vector3(-0.1, 3.3, 0)], 0.26, 0.12, 6, Color("#8a8f94"))
			for i in 5:
				var a := TAU * float(i) / 5.0 + rng.randf() * 0.5
				var y := 1.7 + 0.38 * float(i)
				var tip := Vector3(cos(a) * 1.35, y + 0.75, sin(a) * 1.35)
				pen.tube([Vector3(0, y, 0), Vector3(cos(a) * 0.7, y + 0.25, sin(a) * 0.7), tip], 0.1, 0.03, 4, Color("#9aa0a4"))
				for k in 2:
					var at := Vector3(cos(a), 0, sin(a)) * (0.7 + 0.5 * float(k)) + Vector3(0, y + 0.3 + 0.35 * float(k), 0)
					pen.tube([at, at - Vector3(0, rng.randf_range(0.5, 1.0), 0)], 0.07, 0.01, 4, MOSS, 0.1, 0.9)
		"mangrove":
			for i in 6:
				var a := TAU * float(i) / 6.0
				pen.tube([Vector3(cos(a), -0.2, sin(a)) * 0.9, Vector3(cos(a) * 0.5, 0.7, sin(a) * 0.5), Vector3(0, 1.2, 0)], 0.07, 0.09, 4, Color("#6f5a4c"))
			pen.tube([Vector3(0, 1.1, 0), Vector3(0.1, 2.3, 0)], 0.17, 0.1, 5, Color("#7a6454"))
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.4
				pen.blob(Vector3(cos(a) * 0.65, 2.4 + 0.25 * float(i % 2), sin(a) * 0.65), Vector3(0.85, 0.5, 0.85), Color("#28564e"), Color("#5a9a78"), rng, 0.2, 0.4, 7, 4)
		"nipa":
			for i in 9:
				var a := TAU * float(i) / 9.0 + rng.randf() * 0.4
				pen.leaf(Vector3(cos(a), 0, sin(a)) * 0.12, a, rng.randf_range(1.1, 1.7), 0.2, rng.randf_range(1.5, 2.5), 0.7, Color("#4a8068"), 4, 0.5)
		"nipa_far":  # upright fronds in the haze
			for i in 5:
				var a := TAU * float(i) / 5.0
				pen.tube([Vector3(0, -0.2, 0), Vector3(cos(a) * 0.5, 2.2, sin(a) * 0.5), Vector3(cos(a) * 1.5, 3.4, sin(a) * 1.5)], 0.28, 0.03, 3, Color("#35645c").lerp(Color("#5a8f7c"), 0.25 * float(i % 3)))
		"cattail":
			for i in 7:
				var at := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
				var h := rng.randf_range(0.7, 1.25)
				pen.tube([at, at + Vector3(0.04, h, 0)], 0.018, 0.012, 3, Color("#6f9a6a"), 0.0, 0.7)
				if i % 2 == 0:
					pen.tube([at + Vector3(0.03, h * 0.72, 0), at + Vector3(0.04, h, 0)], 0.05, 0.04, 5, Color("#8a5a3a"), 0.6, 0.7)
		"ghost_lotus":
			for i in 7:
				var a := TAU * float(i) / 7.0
				pen.leaf(Vector3(0, 0.05, 0), a, 0.26, 0.12, 0.2, 0.0, Color("#e4d8ff"), 2, 0.2)
			pen.blob(Vector3(0, 0.13, 0), Vector3.ONE * 0.06, Color("#fff0b0"), Color("#fffbe0"), rng, 0.0, 0.0, 6, 3)
		"tiles":  # fallen roof tiles
			for i in 5:
				pen.box(Vector3(rng.randf_range(-0.4, 0.4), 0.04 + 0.03 * float(i % 2), rng.randf_range(-0.4, 0.4)), Vector3(0.28, 0.05, 0.2), TILE.lerp(Color("#7a4a44"), rng.randf()), Basis(Vector3.UP, rng.randf() * TAU))
		"broken_wall":
			var w := rng.randf_range(1.1, 1.7)
			pen.box(Vector3(0, 0.6, 0), Vector3(w, 1.6, 0.45), STONE_DARK.lerp(STONE, rng.randf()))
			pen.box(Vector3(w * 0.2, 1.7, 0), Vector3(w * 0.5, 0.8, 0.42), STONE)
			pen.box(Vector3(-w * 0.2, 0.03, 0.45), Vector3(0.5, 0.3, 0.4), STONE, Basis(Vector3.UP, 0.5))
			pen.blob(Vector3(w * 0.2, 2.1, 0), Vector3(0.45, 0.14, 0.3), MOSS, MOSS.lightened(0.2), rng, 0.2, 0.1, 7, 3)
		_:
			return false
	return true


## A tiled house: stone below, wood and capiz windows above. `lit` windows glow.
static func _house(pen: MeshPen, rng: RandomNumberGenerator, lit: bool) -> void:
	var wall := STONE.lerp(Color("#c9b9a0"), rng.randf() * 0.6)
	pen.box(Vector3(0, 0.85, 0), Vector3(3.3, 1.9, 2.9), wall)
	pen.box(Vector3(0, 0.1, 0), Vector3(3.5, 0.4, 3.1), STONE_DARK)
	pen.box(Vector3(0, 0.75, 1.47), Vector3(0.95, 1.5, 0.1), WOOD.darkened(0.3))
	pen.box(Vector3(0, 0.75, 1.53), Vector3(0.7, 1.3, 0.06), WOOD)
	pen.box(Vector3(0, 2.6, 0), Vector3(3.7, 1.6, 3.3), WOOD.lightened(0.12))
	pen.box(Vector3(0, 1.84, 0), Vector3(3.9, 0.16, 3.5), WOOD.darkened(0.2))
	for side in 4:
		var b := Basis(Vector3.UP, PI * 0.5 * float(side))
		var out := 1.68 if side % 2 == 0 else 1.88
		for i in 3:
			var on := lit and (i + side) % 2 == 0
			pen.box(b * Vector3(-1.0 + float(i), 2.65, out), Vector3(0.78, 0.95, 0.06), CAPIZ if on else Color("#7f96a4"), b)
			pen.box(b * Vector3(-1.0 + float(i), 2.65, out + 0.03), Vector3(0.05, 0.95, 0.05), WOOD.darkened(0.25), b)
			pen.box(b * Vector3(-1.0 + float(i), 2.65, out + 0.03), Vector3(0.78, 0.05, 0.05), WOOD.darkened(0.25), b)
	_roof(pen, 3.4, 2.2, 1.95, 1.4)


## A hipped tile roof, eaves at `y`.
static func _roof(pen: MeshPen, y: float, w: float, d: float, h: float) -> void:
	var c := [Vector3(-w, y, -d), Vector3(w, y, -d), Vector3(w, y, d), Vector3(-w, y, d)]
	var a := Vector3(-w * 0.45, y + h, 0)
	var b := Vector3(w * 0.45, y + h, 0)
	pen.quad(c[3], c[2], b, a, Vector3(0, 0.8, 0.6), TILE)
	pen.quad(c[1], c[0], a, b, Vector3(0, 0.8, -0.6), TILE.darkened(0.12))
	pen.flat_tri(c[2], c[1], b, Vector3(0.6, 0.8, 0), TILE.darkened(0.2))
	pen.flat_tri(c[0], c[3], a, Vector3(-0.6, 0.8, 0), TILE.darkened(0.06))
	pen.quad(c[0], c[1], c[2], c[3], Vector3.DOWN, WOOD.darkened(0.4))
	pen.box((a + b) * 0.5, Vector3(w * 0.98, 0.16, 0.2), TILE.lightened(0.15))
	for i in 3:
		var k := 0.25 + 0.25 * float(i)
		pen.box(Vector3(0, y + h * k + 0.03, d * (1.0 - k) + 0.03), Vector3(w * 2.0 * (1.0 - k * 0.55), 0.06, 0.08), TILE.darkened(0.25))


static func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"tile_house":
			_house(pen, rng, true)
		"dark_house":
			_house(pen, rng, false)
		"sunken_roof":  # only the top storey shows
			pen.box(Vector3(0, 0.2, 0), Vector3(3.6, 1.3, 3.0), WOOD)
			for i in 3:
				pen.box(Vector3(-1.0 + float(i), 0.35, 1.52), Vector3(0.75, 0.6, 0.06), Color("#6f8796"))
			_roof(pen, 0.85, 2.15, 1.85, 1.35)
			pen.blob(Vector3(0.6, 1.75, 0.7), Vector3(0.6, 0.12, 0.45), MOSS, MOSS.lightened(0.2), rng, 0.2, 0.0, 7, 3)
		"chapel":
			pen.box(Vector3(0, 2.1, -0.3), Vector3(3.7, 4.4, 3.2), STONE)
			pen.box(Vector3(0, 2.3, 1.4), Vector3(4.1, 4.8, 0.4), STONE.lightened(0.12))
			pen.flat_tri(Vector3(-2.05, 4.7, 1.6), Vector3(2.05, 4.7, 1.6), Vector3(0, 6.3, 1.6), Vector3.BACK, STONE.lightened(0.12))
			pen.flat_tri(Vector3(2.05, 4.7, 1.2), Vector3(-2.05, 4.7, 1.2), Vector3(0, 6.3, 1.2), Vector3.FORWARD, STONE_DARK)
			for s: float in [-1.0, 1.0]:
				pen.box(Vector3(s * 1.75, 2.3, 1.65), Vector3(0.42, 4.8, 0.3), STONE)
				pen.box(Vector3(s * 0.85, 3.0, 1.62), Vector3(0.42, 0.95, 0.06), CAPIZ)
				pen.quad(Vector3(s * 2.1, 4.2, -2.0), Vector3(s * 2.1, 4.2, 1.2), Vector3(0, 5.8, 1.2), Vector3(0, 5.8, -2.0), Vector3(s * 0.6, 0.8, 0), TILE.darkened(0.08))
			pen.box(Vector3(0, 1.1, 1.63), Vector3(1.2, 2.3, 0.08), WOOD.darkened(0.2))
			for i in 9:
				var a := PI * float(i) / 8.0
				pen.box(Vector3(cos(a) * 0.72, 2.3 + sin(a) * 0.6, 1.66), Vector3(0.24, 0.24, 0.14), STONE_DARK)
			for i in 10:  # a rose window
				var a := TAU * float(i) / 10.0
				pen.box(Vector3(cos(a) * 0.42, 4.6 + sin(a) * 0.42, 1.64), Vector3(0.2, 0.2, 0.08), Color("#8ff2ff") if i % 2 else CAPIZ)
		"bell_tower":
			for i in 3:
				var w := 3.0 - 0.45 * float(i)
				pen.box(Vector3(0, 1.3 + 2.5 * float(i), 0), Vector3(w, 2.5, w), STONE.lerp(STONE_DARK, 0.18 * float(i % 2)))
				pen.box(Vector3(0, 2.55 + 2.5 * float(i), 0), Vector3(w + 0.3, 0.2, w + 0.3), STONE.lightened(0.14))
				for side in 4:
					var b := Basis(Vector3.UP, PI * 0.5 * float(side))
					pen.box(b * Vector3(0, 1.3 + 2.5 * float(i), w * 0.5 + 0.01), Vector3(0.8, 1.4, 0.08), Color("#2a3644") if i < 2 else Color("#ffd98a"), b)
			pen.tube([Vector3(0, 7.7, 0), Vector3(0, 8.2, 0), Vector3(0, 9.5, 0)], 1.35, 0.05, 8, TILE)
		"tomb":
			pen.box(Vector3(0, 0.45, 0), Vector3(2.3, 1.0, 3.4), STONE)
			pen.box(Vector3(0, 1.02, 0), Vector3(2.6, 0.2, 3.7), STONE.lightened(0.14))
			pen.box(Vector3(0, 1.7, -1.4), Vector3(1.5, 1.3, 0.3), STONE_DARK)
			pen.blob(Vector3(0, 2.35, -1.4), Vector3(0.75, 0.32, 0.15), STONE_DARK, STONE, rng, 0.0, 0.0, 10, 4)
			pen.box(Vector3(0.6, 1.25, 1.1), Vector3(0.16, 0.3, 0.16), Color("#ffe08a"))
		"pew":  # a chapel bench, gone green at the feet
			for s: float in [-1.6, 0.0, 1.6]:
				pen.box(Vector3(s, 0.45, 0), Vector3(0.24, 1.0, 1.7), WOOD.darkened(0.25).lerp(MOSS, 0.25))
			pen.box(Vector3(0, 0.95, 0.15), Vector3(3.9, 0.2, 1.3), WOOD.lightened(0.08))
			pen.box(Vector3(0, 1.65, -0.6), Vector3(3.9, 1.1, 0.2), WOOD, Basis(Vector3.RIGHT, -0.12))
			pen.box(Vector3(0, 2.2, -0.68), Vector3(4.0, 0.16, 0.34), WOOD.lightened(0.16))
		"table":  # laid for a supper nobody sat down to
			for s: Vector2 in [Vector2(-1.3, -0.8), Vector2(1.3, -0.8), Vector2(-1.3, 0.8), Vector2(1.3, 0.8)]:
				pen.box(Vector3(s.x, 0.75, s.y), Vector3(0.24, 1.5, 0.24), WOOD.darkened(0.2))
			pen.box(Vector3(0, 1.55, 0), Vector3(3.2, 0.2, 2.2), WOOD.lightened(0.16))
			for i in 3:
				pen.tube([Vector3(-0.95 + 0.95 * float(i), 1.65, 0.35), Vector3(-0.95 + 0.95 * float(i), 1.75, 0.35)], 0.36, 0.42, 9, Color("#dfe8ea"))
			pen.tube([Vector3(0.2, 1.65, -0.5), Vector3(0.2, 2.1, -0.5), Vector3(0.2, 2.35, -0.5)], 0.3, 0.14, 8, Color("#6fa0b0"))
			for s: float in [-1.0, 1.0]:
				pen.box(Vector3(s * 0.8, 0.8, 1.65), Vector3(1.0, 0.16, 0.8), WOOD)
				pen.box(Vector3(s * 0.8, 0.4, 1.65), Vector3(0.8, 0.8, 0.14), WOOD.darkened(0.2))
		"column":  # a broken one, and the piece that fell off it
			pen.box(Vector3(0, 0.25, 0), Vector3(2.9, 0.7, 2.9), STONE_DARK)
			var tall := rng.randf_range(3.2, 5.2)
			pen.tube([Vector3(0, 0.5, 0), Vector3(0, tall * 0.6, 0), Vector3(0.06, tall, 0)], 1.05, 0.92, 10, STONE)
			for i in 3:
				pen.tube([Vector3(0, 0.9 + tall * 0.28 * float(i), 0), Vector3(0, 1.1 + tall * 0.28 * float(i), 0)], 1.16, 1.16, 10, STONE.darkened(0.12))
			pen.blob(Vector3(0.1, tall, 0), Vector3(0.95, 0.25, 0.95), MOSS, MOSS.lightened(0.2), rng, 0.2, 0.1, 9, 3)
		"capiz_lamp":  # a post with a star lantern
			pen.box(Vector3(0, 1.3, 0), Vector3(0.14, 2.7, 0.14), WOOD)
			pen.box(Vector3(0.3, 2.6, 0), Vector3(0.7, 0.09, 0.09), WOOD)
			for i in 5:
				var a := TAU * float(i) / 5.0 + PI * 0.5
				pen.box(Vector3(0.55, 2.15, 0) + Vector3(cos(a), sin(a), 0) * 0.2, Vector3(0.3, 0.13, 0.13), CAPIZ if i % 2 else Color("#ff9a7a"), Basis(Vector3.BACK, a))
		"fishpot":
			for i in 3:
				var at := Vector3(0.5 * float(i) - 0.5, 0.35, 0.2 * float(i % 2))
				pen.tube([at - Vector3(0, 0.4, 0), at, at + Vector3(0, 0.45, 0)], 0.3, 0.16, 8, Color("#b08a58"))
				pen.box(at + Vector3(0, 0.05, 0), Vector3(0.62, 0.05, 0.62), WOOD)
		_:
			return false
	return true
