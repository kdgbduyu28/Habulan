class_name Flora
extends RefCounted
## The plants of a Philippine lowland forest, built in code: one shared mesh per kind, base at
## y 0, metres at scale 1. LevelBuilder and GroundCover place them in MultiMeshes.

const FOLIAGE: Shader = preload("res://assets/shaders/foliage.gdshader")

const TREES: PackedStringArray = ["broadleaf_a", "broadleaf_b", "bamboo", "banana", "coconut", "tibig", "bare"]
const UNDERGROWTH: PackedStringArray = ["bush", "fern", "gabi", "sapling"]
const COVER: PackedStringArray = [
	"grass", "grass_tall", "flowers", "leaves", "pebbles", "reeds", "lily", "mushrooms", "roots", "vines",
]

const BARK := Color("#5b4636")
const BARK_DARK := Color("#44372f")
const LEAF_LOW := Color("#24483a")
const LEAF_HIGH := Color("#5f8f4c")

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


## The shared plant material for a mood `tint`; `glow` > 0 for mushrooms.
static func material(tint: Color, glow := 0.0) -> ShaderMaterial:
	var key := "%s|%s" % [tint.to_html(false), glow]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FOLIAGE
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("glow", glow)
		_mats[key] = m
	return _mats[key]


## The mesh for `kind` in a mood `tint`, or null for an unknown kind.
static func mesh(kind: String, tint := Color.WHITE) -> ArrayMesh:
	var key := "%s|%s" % [kind, tint.to_html(false)]
	if _meshes.has(key):
		return _meshes[key]
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	match kind:
		"broadleaf_a":
			_broadleaf(pen, rng, 5.6, 0.35)
		"broadleaf_b":
			_broadleaf(pen, rng, 6.8, -0.5)
		"bamboo":
			_bamboo(pen, rng)
		"banana":
			_banana(pen, rng)
		"coconut":
			_coconut(pen, rng)
		"tibig":
			_tibig(pen, rng)
		"bare":
			_bare(pen, rng)
		"bush":
			for i in 3:
				var a := TAU * float(i) / 3.0 + rng.randf()
				var r := rng.randf_range(0.42, 0.62)
				pen.blob(Vector3(cos(a) * 0.36, r * 0.7, sin(a) * 0.36), Vector3(r, r * 0.85, r),
						LEAF_LOW, Color("#6a9650"), rng, 0.18, 0.4, 6, 3)
		"fern":
			for i in 8:
				pen.leaf(Vector3(0, 0.05, 0), TAU * float(i) / 8.0 + rng.randf_range(-0.2, 0.2),
						rng.randf_range(0.7, 1.0), 0.26, 0.95, 0.75, Color("#4f8a4a"), 3, 0.8)
		"gabi":
			for i in 5:
				var yaw := TAU * float(i) / 5.0 + rng.randf_range(-0.3, 0.3)
				var top := Vector3(sin(yaw) * 0.3, rng.randf_range(0.5, 0.9), cos(yaw) * 0.3)
				pen.tube([Vector3.ZERO, top * Vector3(0.5, 0.65, 0.5), top], 0.03, 0.02, 3, Color("#5f8450"), 0.0, 0.5)
				pen.leaf(top, yaw, 0.65, 0.6, 0.05, 0.38, Color("#5b9a58"), 3, 0.8, 0.12)
		"sapling":
			pen.tube([Vector3.ZERO, Vector3(0.05, 0.8, 0), Vector3(0.0, 1.6, 0.05)], 0.05, 0.03, 4, BARK, 0.0, 0.5)
			for i in 7:
				pen.leaf(Vector3(0, 0.7 + 0.14 * float(i), 0), float(i) * 2.4, 0.6, 0.24, 0.3, 0.35,
						Color("#6d9c4e"), 2, 1.0)
		"grass":
			_blades(pen, rng, 11, 0.16, 0.34, 0.3, Color("#4b7a48"), Color("#83a85c"))
		"grass_tall":
			_blades(pen, rng, 12, 0.4, 0.75, 0.26, Color("#476f45"), Color("#98ad62"))
		"reeds":
			_blades(pen, rng, 11, 0.7, 1.3, 0.3, Color("#4f7350"), Color("#a9b070"))
			for i in 3:
				var at := Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.9, 1.2), rng.randf_range(-0.2, 0.2))
				pen.box(at, Vector3(0.06, 0.24, 0.06), Color(Color("#7a5638"), 0.8))
		"flowers":  # sampaguita: small white stars over leaves
			_blades(pen, rng, 6, 0.14, 0.26, 0.24, Color("#3f7047"), Color("#6f9c58"))
			for i in 6:
				var at := Vector3(rng.randf_range(-0.26, 0.26), rng.randf_range(0.2, 0.34), rng.randf_range(-0.26, 0.26))
				for k in 4:
					pen.leaf(at, TAU * float(k) / 4.0 + rng.randf(), 0.075, 0.06, 0.02, 0.0, Color("#fbf6e4"), 1, 0.4)
		"leaves":
			for i in 9:
				var at := Vector3(rng.randf_range(-0.6, 0.6), 0.075, rng.randf_range(-0.6, 0.6))
				pen.leaf(at, rng.randf() * TAU, rng.randf_range(0.14, 0.24), 0.11, 0.02, 0.02,
						[Color("#a8703c"), Color("#8a5a34"), Color("#b08a48")][rng.randi() % 3], 1, 0.0)
		"pebbles":
			for i in 5:
				var r := rng.randf_range(0.05, 0.15)
				pen.blob(Vector3(rng.randf_range(-0.6, 0.6), r * 0.55, rng.randf_range(-0.6, 0.6)),
						Vector3(r, r * 0.65, r), Color("#4c4c56"), Color("#8b8b92"), rng, 0.2, 0.0, 5, 3)
		"lily":
			for i in 4:
				_lily_pad(pen, Vector3(rng.randf_range(-0.6, 0.6), 0.02 + 0.004 * float(i), rng.randf_range(-0.6, 0.6)),
						rng.randf_range(0.2, 0.36), rng.randf() * TAU)
			for k in 6:
				pen.leaf(Vector3(0.1, 0.05, 0.1), TAU * float(k) / 6.0, 0.17, 0.1, 0.16, 0.05, Color("#f0b8d0"), 1, 0.0)
		"vines":  # hangs from y 0 down a wall face that looks toward +Z
			for i in 5:
				var x := -0.8 + 0.4 * float(i) + rng.randf_range(-0.12, 0.12)
				var drop := rng.randf_range(1.0, 2.3)
				pen.tube([Vector3(x, 0, 0.03), Vector3(x + 0.06, -drop * 0.5, 0.08), Vector3(x, -drop, 0.05)],
						0.025, 0.012, 3, Color("#4a5a38"), 0.0, 0.5)
				for k in 6:
					var y := -drop * (float(k) + 0.6) / 6.5
					pen.leaf(Vector3(x, y, 0.06), rng.randf_range(-1.1, 1.1), 0.24, 0.16, 0.02, 0.16, Color("#4f8450"), 1, 0.5)
		"mushrooms":
			for i in 5:
				var h := rng.randf_range(0.1, 0.24)
				var at := Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25))
				pen.tube([at, at + Vector3.UP * h], 0.025, 0.02, 4, Color("#bfe0d0"))
				pen.blob(at + Vector3.UP * h, Vector3(0.09, 0.05, 0.09), Color("#58c8b8"), Color("#a8ffe6"), rng, 0.05, 0.0, 6, 3)
		"roots":
			for i in 5:
				var a := TAU * float(i) / 5.0 + rng.randf_range(-0.4, 0.4)
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.3, 0.3)
				pen.tube([Vector3(0, 0.12, 0), d * 0.5 + s + Vector3(0, 0.1, 0), d * 1.15 + Vector3(0, -0.05, 0)],
						0.12, 0.03, 4, BARK)
		_:
			if not BurrowLook.draw(pen, rng, kind) and not WorldPacks.draw_plant(pen, rng, kind):
				return null
	var out := pen.commit(material(tint, 0.9 if kind == "mushrooms" else float(BurrowLook.GLOW.get(kind, WorldPacks.dict("plant_glow").get(kind, 0.0)))))
	_meshes[key] = out
	return out


static func _broadleaf(pen: MeshPen, rng: RandomNumberGenerator, h: float, lean: float) -> void:
	var fork := Vector3(lean * 0.5, h * 0.48, lean * 0.3)
	pen.tube([Vector3.ZERO, Vector3(lean * 0.15, h * 0.24, 0.0), fork], 0.3, 0.17, 6, BARK)
	for i in 3:  # root flare
		var a := TAU * float(i) / 3.0 + 0.4
		pen.tube([Vector3(cos(a) * 0.55, -0.08, sin(a) * 0.55), Vector3(cos(a) * 0.12, 0.45, sin(a) * 0.12)],
				0.08, 0.14, 4, BARK_DARK)
	for i in 3:
		var a := TAU * float(i) / 3.0 + rng.randf()
		var tip := fork + Vector3(cos(a) * 0.95, h * rng.randf_range(0.14, 0.26), sin(a) * 0.95)
		pen.tube([fork, fork.lerp(tip, 0.55) + Vector3.UP * 0.1, tip], 0.12, 0.06, 4, BARK, 0.0, 0.2)
		var r := rng.randf_range(1.15, 1.4)
		pen.blob(tip + Vector3.UP * 0.35, Vector3(r, r * 0.72, r), LEAF_LOW, LEAF_HIGH, rng, 0.17, 0.6)
	pen.blob(fork + Vector3(0, h * 0.42, 0), Vector3(1.35, 1.0, 1.35), LEAF_LOW, Color("#79a552"), rng, 0.17, 0.8)


static func _bamboo(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	for i in 8:
		var a := TAU * float(i) / 8.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var r := rng.randf_range(0.12, 0.42)
		var h := rng.randf_range(4.6, 7.0)
		var bend := rng.randf_range(0.5, 1.5)
		var pts := [d * r, d * (r + bend * 0.12) + Vector3.UP * h * 0.4,
				d * (r + bend * 0.45) + Vector3.UP * h * 0.75, d * (r + bend) + Vector3.UP * h]
		pen.tube(pts, 0.065, 0.025, 5, [Color("#7f9a4a"), Color("#94a85a"), Color("#6d8a48")][i % 3], 0.0, 1.4)
		for k in 7:
			var t := 0.42 + 0.58 * float(k) / 6.0
			var at := d * (r + bend * t * t) + Vector3.UP * h * t
			pen.leaf(at, rng.randf() * TAU, rng.randf_range(0.6, 1.0), 0.2, 0.15, 0.55, Color("#7fa850"), 2, 1.4)


static func _banana(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	for s in 2:
		var root := Vector3(0.55 * float(s), 0, 0.35 * float(s))
		var h := 2.3 - 0.8 * float(s)
		pen.tube([root, root + Vector3(0.05, h * 0.55, 0), root + Vector3(0.0, h, 0.04)], 0.17, 0.09, 6, Color("#8a8f52"), 0.0, 0.3)
		for i in 7:
			var yaw := TAU * float(i) / 7.0 + rng.randf_range(-0.25, 0.25)
			pen.leaf(root + Vector3(0, h - 0.05, 0), yaw, rng.randf_range(1.5, 2.1) * (1.0 - 0.25 * float(s)), 0.62,
					rng.randf_range(1.5, 2.2), rng.randf_range(1.5, 2.4), Color("#6fa04c"), 4, 0.8, 0.3)


static func _coconut(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	var top := Vector3(1.0, 7.2, 0.3)
	pen.tube([Vector3.ZERO, Vector3(0.12, 1.8, 0), Vector3(0.45, 4.4, 0.1), top], 0.24, 0.13, 6, Color("#86735c"), 0.0, 0.7)
	for i in 11:
		pen.leaf(top, TAU * float(i) / 11.0 + rng.randf_range(-0.15, 0.15), rng.randf_range(2.1, 2.7), 0.55,
				rng.randf_range(0.7, 1.7), rng.randf_range(1.9, 2.8), Color("#6b9448"), 4, 1.3, -0.5)
	for i in 4:
		var a := TAU * float(i) / 4.0
		pen.blob(top + Vector3(cos(a) * 0.22, -0.22, sin(a) * 0.22), Vector3.ONE * 0.15, Color("#5a4a2c"),
				Color("#8a8a44"), rng, 0.05, 0.7, 5, 3)


## A small many-stemmed fig that fills the space under the tall trees.
static func _tibig(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	for i in 4:
		var a := TAU * float(i) / 4.0 + rng.randf()
		var tip := Vector3(cos(a) * 0.8, rng.randf_range(2.0, 3.0), sin(a) * 0.8)
		pen.tube([Vector3(cos(a) * 0.12, 0, sin(a) * 0.12), tip * Vector3(0.4, 0.55, 0.4), tip], 0.1, 0.05, 4, BARK_DARK, 0.0, 0.3)
		var r := rng.randf_range(0.8, 1.05)
		pen.blob(tip, Vector3(r, r * 0.8, r), LEAF_LOW, Color("#4f8656"), rng, 0.2, 0.6, 6, 3)


## A leafless, crooked tree for the haunted places.
static func _bare(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	var col := Color("#5c5058")
	var fork := Vector3(0.35, 2.6, -0.1)
	pen.tube([Vector3.ZERO, Vector3(-0.2, 1.3, 0.1), fork], 0.32, 0.18, 6, col)
	for i in 5:
		var a := TAU * float(i) / 5.0 + rng.randf()
		var elbow := fork + Vector3(cos(a) * 0.8, rng.randf_range(0.4, 1.0), sin(a) * 0.8)
		var tip := elbow + Vector3(cos(a + 0.7) * 0.9, rng.randf_range(0.7, 1.5), sin(a + 0.7) * 0.9)
		pen.tube([fork, elbow, tip], 0.12, 0.02, 4, col, 0.0, 0.4)
		pen.tube([elbow, elbow + Vector3(cos(a - 0.9) * 0.8, 0.5, sin(a - 0.9) * 0.8)], 0.06, 0.015, 3, col, 0.1, 0.4)


static func _blades(pen: MeshPen, rng: RandomNumberGenerator, n: int, low: float, high: float,
		spread: float, base: Color, tip: Color) -> void:
	for i in n:
		var at := Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0, sin(yaw)) * 0.028
		var h := rng.randf_range(low, high)
		var bend := Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)) * h
		var up := Vector3.UP
		pen.tri(at - side, at + side, at + bend, up, up, up, Color(base, 0.0), Color(base, 0.0), Color(tip, 1.0))


static func _lily_pad(pen: MeshPen, at: Vector3, r: float, turn: float) -> void:
	for k in 7:  # seven of eight wedges: the notch is the eighth
		var a := turn + TAU * float(k) / 8.0
		var b := turn + TAU * float(k + 1) / 8.0
		pen.flat_tri(at, at + Vector3(cos(a), 0, sin(a)) * r, at + Vector3(cos(b), 0, sin(b)) * r,
				Vector3.UP, Color(Color("#4f8a58"), 0.0))
