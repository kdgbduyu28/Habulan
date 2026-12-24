class_name WoodLook
extends RefCounted
## World 4's plants and set pieces: giant buttressed trees, hanging roots, fan palms, scorched
## trunks, fire lilies, the Watchtree, the tree gate and the carved root totems. Visual only and seeded.

const BARK := Color("#6a5140")
const BARK_DARK := Color("#46352c")
const BARK_PALE := Color("#8c7058")
const LOW := Color("#1f4433")
const HIGH := Color("#5d8f48")
const CHAR := Color("#2a2422")
const ASH := Color("#6e6660")
const EMBER := Color("#ff8a3a")
const FIREFLY := Color("#e6ff8a")
const SAP := Color("#f0a040")
const MOTES := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled%s;
uniform vec4 tint : source_color = vec4(1.0);
uniform float drift = 0.3;
uniform float show = 1.0;
varying float seed;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(o, vec3(12.9, 78.2, 37.7))) * 4375.5);
	float t = TIME * (0.5 + 0.5 * seed) + seed * 40.0;
	o += vec3(sin(t), sin(t * 1.7) * 0.5, cos(t * 1.3)) * drift;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, vec4(o, 1.0));
}
void fragment() {
	float r = length((UV - vec2(0.5)) * 2.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * show * %s;
}
"""

static var _shaders: Dictionary = {}


static func _giant(pen: MeshPen, rng: RandomNumberGenerator, h: float, lean: float) -> void:
	pen.tube([Vector3(0, -0.3, 0), Vector3(0.1, h * 0.34, 0), Vector3(lean, h, 0)], 0.85, 0.42, 8, BARK)
	for i in 6:  # buttress roots
		var a := TAU * float(i) / 6.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		pen.tube([d * 0.45 + Vector3.UP * 2.2, d * 0.95 + Vector3.UP * 0.8, d * rng.randf_range(1.5, 1.9) - Vector3.UP * 0.15], 0.3, 0.12, 4,
				BARK_DARK if i % 2 else BARK_PALE)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var tip := Vector3(lean, h, 0) + d * rng.randf_range(1.2, 1.9) + Vector3.UP * rng.randf_range(-0.4, 0.5)
		pen.tube([Vector3(lean * 0.8, h * 0.82, 0), tip], 0.26, 0.12, 4, BARK)
		pen.blob(tip + Vector3.UP * 0.4, Vector3(1.6, 0.95, 1.6), LOW, HIGH, rng, 0.2, 0.35, 7, 3)
		var hang := d * rng.randf_range(1.0, 1.7) + Vector3(lean, h - 0.3, 0)
		pen.tube([hang, hang + Vector3(0.1, -h * 0.3, 0.05), hang + Vector3(-0.05, -h * rng.randf_range(0.45, 0.62), 0)], 0.05, 0.02, 3, BARK_DARK, 0.0, 0.7)
	pen.blob(Vector3(lean, h + 1.0, 0), Vector3(1.7, 1.0, 1.7), LOW, HIGH.lightened(0.06), rng, 0.18, 0.35, 7, 3)


static func draw(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"giant_a":
			_giant(pen, rng, 7.4, 0.3)
		"giant_b":
			_giant(pen, rng, 9.2, -0.5)
		"giant_far":  # in the haze: a straight trunk and three shelves of crown
			pen.tube([Vector3(0, -0.3, 0), Vector3(0.1, 6.5, 0)], 0.55, 0.3, 5, BARK)
			for i in 3:
				var at := Vector3(0.7 * cos(2.1 * float(i)), 5.4 + 1.1 * float(i), 0.7 * sin(2.1 * float(i)))
				pen.blob(at, Vector3(2.0 - 0.3 * float(i), 0.8, 1.9 - 0.3 * float(i)), LOW, HIGH, rng, 0.14, 0.2, 6, 2)
		"charred_far":
			pen.tube([Vector3(0, -0.3, 0), Vector3(0.2, 3.0, 0), Vector3(-0.1, 6.0, 0.1)], 0.4, 0.08, 4, CHAR)
			for i in 3:
				var a := 2.1 * float(i)
				pen.tube([Vector3(0.1, 3.0 + 0.8 * float(i), 0), Vector3(cos(a) * 1.1, 4.1 + 0.8 * float(i), sin(a) * 1.1)], 0.13, 0.03, 3, CHAR.lightened(0.06))
		"strangler":  # a cage of roots round a tree that is long gone
			for i in 7:
				var a := TAU * float(i) / 7.0
				var b := a + 1.1
				pen.tube([Vector3(cos(a) * 1.15, -0.2, sin(a) * 1.15), Vector3(cos(a + 0.4) * 0.62, 2.0, sin(a + 0.4) * 0.62),
						Vector3(cos(b) * 0.42, 5.0, sin(b) * 0.42)], 0.2, 0.13, 4, BARK_PALE if i % 2 else BARK)
			for i in 3:
				var a := TAU * float(i) / 3.0
				pen.blob(Vector3(cos(a) * 1.0, 5.7, sin(a) * 1.0), Vector3(1.5, 0.95, 1.5), LOW, HIGH, rng, 0.2, 0.35, 7, 3)
		"charred":  # a burnt trunk, still warm in its cracks
			var h := rng.randf_range(3.6, 4.6)
			pen.tube([Vector3(0, -0.2, 0), Vector3(0.15, h * 0.5, 0.05), Vector3(-0.1, h, 0)], 0.5, 0.22, 7, CHAR)
			for i in 3:
				var a := TAU * float(i) / 3.0 + 0.5
				var d := Vector3(cos(a), 0, sin(a))
				pen.tube([d * 0.1 + Vector3.UP * h * (0.55 + 0.13 * float(i)), d * 0.9 + Vector3.UP * h * (0.8 + 0.12 * float(i))], 0.13, 0.04, 4, CHAR.lightened(0.05))
				pen.tube([d * 0.35 + Vector3.UP * 0.5, d * 1.05 - Vector3.UP * 0.1], 0.18, 0.07, 4, CHAR)
				pen.box(d * 0.46 + Vector3.UP * (0.7 + 0.5 * float(i)), Vector3(0.09, 0.5, 0.09), EMBER, Basis(Vector3.UP, a))
		"charred_stump":
			pen.tube([Vector3(0, -0.1, 0), Vector3(0, 0.5, 0)], 0.42, 0.34, 7, CHAR)
			pen.box(Vector3(0, 0.5, 0), Vector3(0.34, 0.05, 0.34), EMBER.darkened(0.25))
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.3
				pen.tube([Vector3(cos(a) * 0.25, 0.25, sin(a) * 0.25), Vector3(cos(a) * 0.75, -0.05, sin(a) * 0.75)], 0.12, 0.05, 4, CHAR)
		"anahaw":  # fan palm leaves on tall stalks
			for i in 6:
				var a := TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
				var d := Vector3(cos(a), 0, sin(a))
				var top := d * rng.randf_range(0.35, 0.6) + Vector3.UP * rng.randf_range(0.65, 1.1)
				pen.tube([Vector3.ZERO, d * 0.15 + Vector3.UP * 0.5, top], 0.025, 0.018, 3, Color("#5f7a3c"), 0.0, 0.5)
				for k in 5:
					var b := a + deg_to_rad(-64.0 + 32.0 * float(k))
					pen.leaf(top, PI * 0.5 - b, 0.42, 0.15, 0.06, 0.2, Color("#4d8a3e").lerp(Color("#2c6238"), rng.randf()), 1, 0.7, 0.15)
		"ash_tuft":
			for i in 9:
				var a := rng.randf() * TAU
				pen.leaf(Vector3(cos(a), 0, sin(a)) * rng.randf() * 0.2, a, rng.randf_range(0.14, 0.26), 0.045, rng.randf_range(0.25, 0.5), 0.12,
						ASH.lerp(Color("#a08a5c"), rng.randf()), 1, 0.7)
		"fire_lily":  # the first green after a fire, with a red flower
			for i in 5:
				pen.leaf(Vector3.ZERO, TAU * float(i) / 5.0, 0.32, 0.07, 0.24, 0.2, Color("#6b9a4a"), 1, 0.6)
			for i in 2:
				var at := Vector3(-0.1 + 0.2 * float(i), 0.52 + 0.14 * float(i), 0.05)
				pen.tube([at * Vector3(1, 0, 1), at], 0.016, 0.012, 3, Color("#6b8a4a"), 0.0, 0.5)
				for k in 5:
					pen.leaf(at, TAU * float(k) / 5.0, 0.16, 0.06, 0.14, 0.08, Color("#e0523a"), 1, 0.5)
		"glow_fern":  # ferns with fireflies asleep on them
			for i in 7:
				var a := TAU * float(i) / 7.0 + rng.randf_range(-0.2, 0.2)
				pen.leaf(Vector3.ZERO, a, rng.randf_range(0.5, 0.7), 0.17, 0.42, 0.42, Color("#2f7a58").lerp(Color("#4f9a5c"), rng.randf()), 2, 0.8)
				if i % 2 == 0:
					pen.box(Vector3(sin(a) * 0.4, 0.42, cos(a) * 0.4), Vector3(0.055, 0.055, 0.055), FIREFLY.lightened(0.3))
		"root_hump":  # a root that comes up for air
			var s := rng.randf_range(0.8, 1.1)
			pen.tube([Vector3(-0.75, -0.15, 0) * s, Vector3(-0.35, 0.26, 0.08) * s, Vector3(0.3, 0.24, -0.06) * s, Vector3(0.75, -0.15, 0.05) * s], 0.12, 0.1, 5, BARK_PALE)
			pen.tube([Vector3(-0.3, -0.1, 0.5) * s, Vector3(0.05, 0.16, 0.2) * s, Vector3(0.3, -0.1, -0.35) * s], 0.07, 0.05, 4, BARK)
		_:
			return false
	return true


static func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"watchtree":
			_watchtree(pen, rng)
		"tree_gate":
			_tree_gate(pen, rng)
		"root_totem":
			_totem(pen)
		"fallen_giant":  # a cut giant, its rings still showing, green again along the top
			pen.tube([Vector3(-2.1, 0.75, 0), Vector3(0, 0.85, 0.1), Vector3(2.1, 0.8, -0.05)], 0.9, 0.78, 9, BARK)
			for s: float in [-1.0, 1.0]:
				for ring in 3:
					var r := 0.78 - 0.24 * float(ring)
					pen.tube([Vector3(2.08 * s, 0.77, 0), Vector3((2.13 + 0.03 * float(ring)) * s, 0.77, 0)], r, r, 9, Color("#d8b078") if ring % 2 == 0 else Color("#a87a4c"))
			for i in 7:
				var x := -1.8 + 0.6 * float(i)
				pen.blob(Vector3(x, 1.55, rng.randf_range(-0.3, 0.3)), Vector3(0.42, 0.14, 0.4), Color("#3c6a3a"), Color("#7aa850"), rng, 0.2, 0.2, 6, 3)
				if i % 3 == 1:
					pen.leaf(Vector3(x, 1.6, 0), rng.randf() * TAU, 0.5, 0.16, 0.6, 0.2, Color("#8ac050"), 2, 0.8)
		"charcoal_mound":  # a smouldering earth kiln
			pen.blob(Vector3(0, 0.55, 0), Vector3(1.75, 1.2, 1.6), CHAR, ASH, rng, 0.08, 0.0, 11, 5)
			for i in 6:
				var a := TAU * float(i) / 6.0
				pen.box(Vector3(cos(a) * 1.5, 0.45, sin(a) * 1.38), Vector3(0.24, 0.18, 0.24), EMBER, Basis(Vector3.UP, -a))
			for i in 7:
				var a := TAU * float(i) / 7.0 + 0.2
				pen.tube([Vector3(cos(a) * 1.7, 0.1, sin(a) * 1.55), Vector3(cos(a) * 0.5, 1.75, sin(a) * 0.45)], 0.08, 0.06, 4, CHAR.lightened(0.08))
		"offering_stump":  # a stump with what people leave for the one who lives upstairs
			pen.tube([Vector3(0, -0.1, 0), Vector3(0, 0.62, 0)], 0.62, 0.5, 9, BARK)
			pen.tube([Vector3(0, 0.6, 0), Vector3(0, 0.66, 0)], 0.5, 0.5, 9, Color("#c89c68"))
			for i in 5:
				var a := TAU * float(i) / 5.0
				pen.tube([Vector3(cos(a) * 0.42, 0.3, sin(a) * 0.42), Vector3(cos(a) * 0.95, -0.05, sin(a) * 0.95)], 0.15, 0.06, 4, BARK_DARK)
			pen.leaf(Vector3(-0.3, 0.69, 0), 1.2, 0.5, 0.26, 0.03, 0.05, Color("#4d8a3e"), 2, 0.0)
			for i in 3:
				pen.box(Vector3(-0.08 + 0.1 * float(i), 0.74, 0.02), Vector3(0.07, 0.07, 0.34), Color("#7a4a28"), Basis(Vector3.UP, 0.25))
			pen.blob(Vector3(0.2, 0.76, -0.2), Vector3(0.13, 0.09, 0.13), Color("#efe6d2"), Color.WHITE, rng, 0.05, 0.0, 6, 3)
			pen.box(Vector3(0.02, 0.78, 0.28), Vector3(0.1, 0.22, 0.1), Color("#ffcf7a"))
		"root_arbor":  # living roots arched over a path
			for s: float in [-1.0, 1.0]:
				for i in 3:
					var z := -0.4 + 0.4 * float(i)
					pen.tube([Vector3(1.75 * s, -0.1, z), Vector3((1.8 - 0.1 * float(i)) * s, 1.7, z * 0.6), Vector3(1.0 * s, 3.2, z * 0.3), Vector3(-0.1 * s, 3.65 + 0.12 * float(i), 0)],
							0.2, 0.11, 5, [BARK, BARK_PALE, BARK_DARK][i])
			for i in 8:
				var x := -1.3 + 0.37 * float(i)
				pen.tube([Vector3(x, 3.5 - absf(x) * 0.4, 0.05), Vector3(x + 0.04, 2.7 - 0.25 * float(i % 3), 0.1)], 0.03, 0.012, 3, BARK_DARK, 0.0, 0.8)
				if i % 2 == 0:
					pen.box(Vector3(x + 0.04, 2.66 - 0.25 * float(i % 3), 0.1), Vector3(0.07, 0.09, 0.07), FIREFLY)
		_:
			return false
	return true


## The great tree the Kapre keeps: seven storeys of trunk, windows of light, a crown like a hill.
static func _watchtree(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	pen.tube([Vector3(0, -0.3, 0), Vector3(0.1, 4.0, 0), Vector3(-0.15, 9.0, 0.1), Vector3(0, 13.5, 0)], 1.75, 1.0, 12, BARK)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		pen.tube([d * 0.9 + Vector3.UP * 5.4, d * 1.45 + Vector3.UP * 2.0, d * 1.95 - Vector3.UP * 0.2], 0.42, 0.2, 5, BARK_DARK if i % 2 else BARK_PALE)
	for i in 9:  # lit hollows winding up the trunk
		var a := 0.9 * float(i)
		var y := 2.4 + 1.15 * float(i)
		var r := lerpf(1.72, 1.12, y / 13.5)
		pen.blob(Vector3(cos(a) * r, y, sin(a) * r), Vector3(0.3, 0.42, 0.3), Color("#ffb45a"), Color("#fff0b0"), rng, 0.04, 0.0, 7, 4)
	for i in 9:
		var a := TAU * float(i) / 9.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		var tip := d * rng.randf_range(4.2, 5.6) + Vector3.UP * rng.randf_range(13.2, 15.4)
		pen.tube([d * 0.5 + Vector3.UP * 11.4, d * 2.4 + Vector3.UP * 13.0, tip], 0.5, 0.2, 5, BARK)
		pen.blob(tip + Vector3.UP * 0.8, Vector3(2.7, 1.7, 2.7), LOW, HIGH, rng, 0.17, 0.25, 9, 4)
		pen.box(tip + Vector3(0, -1.0, 0), Vector3(0.24, 0.3, 0.24), Color("#ffe08a"))
		for k in 2:
			var at := d * rng.randf_range(2.6, 4.6) + Vector3(rng.randf_range(-0.6, 0.6), 13.4, rng.randf_range(-0.6, 0.6))
			pen.tube([at, at + Vector3(0.15, -3.5, 0), at + Vector3(0, -rng.randf_range(5.5, 8.5), 0.1)], 0.07, 0.03, 3, BARK_DARK, 0.0, 0.5)
	pen.blob(Vector3(0, 16.6, 0), Vector3(4.4, 2.5, 4.4), LOW, HIGH.lightened(0.08), rng, 0.15, 0.25, 11, 5)


## Two giants grown together over a doorway, with a sleeping face in the wood above it. The
## doorway looks toward +Z.
static func _tree_gate(pen: MeshPen, rng: RandomNumberGenerator) -> void:
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(1.45 * s, -0.2, 0), Vector3(1.35 * s, 2.6, 0), Vector3(0.75 * s, 5.0, 0), Vector3(0.9 * s, 8.4, -0.1)], 0.72, 0.46, 9, BARK if s > 0.0 else BARK_PALE)
		for i in 4:
			var a := TAU * float(i) / 4.0 + 0.4
			var d := Vector3(cos(a), 0, sin(a))
			pen.tube([Vector3(1.4 * s, 1.5, 0) + d * 0.5, Vector3(1.45 * s, -0.1, 0) + d * 1.0], 0.26, 0.1, 4, BARK_DARK)
		pen.blob(Vector3(1.3 * s, 9.2, 0), Vector3(2.0, 1.3, 1.9), LOW, HIGH, rng, 0.18, 0.3, 8, 4)
		pen.tube([Vector3(0.42 * s, 4.62, 0.62), Vector3(0.16 * s, 4.5, 0.7)], 0.07, 0.05, 4, BARK_DARK)  # shut eyes
		pen.box(Vector3(0.95 * s, 3.0, 0.72), Vector3(0.22, 0.3, 0.16), Color("#ffcf7a"))
	pen.blob(Vector3(0, 4.35, 0.1), Vector3(1.05, 0.95, 0.62), BARK_DARK, BARK_PALE, rng, 0.05, 0.0, 9, 5)
	pen.box(Vector3(0, 4.28, 0.72), Vector3(0.2, 0.42, 0.16), BARK_PALE)
	pen.tube([Vector3(-0.32, 3.86, 0.66), Vector3(0, 3.78, 0.72), Vector3(0.32, 3.86, 0.66)], 0.05, 0.05, 4, BARK_DARK)
	for i in 7:  # a beard of roots
		var x := -0.6 + 0.2 * float(i)
		pen.tube([Vector3(x, 3.7, 0.5), Vector3(x * 1.1, 3.2 - 0.15 * float(i % 3), 0.55)], 0.05, 0.02, 3, BARK_DARK, 0.0, 0.6)


## A guardian carved from one trunk: heavy brows, a pipe, and a hollow with a light in its chest.
static func _totem(pen: MeshPen) -> void:
	pen.tube([Vector3(0, -0.2, 0), Vector3(0, 1.6, 0), Vector3(0, 3.6, 0)], 0.92, 0.7, 9, BARK)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		pen.tube([Vector3(cos(a) * 0.6, 0.9, sin(a) * 0.6), Vector3(cos(a) * 1.4, -0.1, sin(a) * 1.4)], 0.24, 0.1, 4, BARK_DARK)
	pen.box(Vector3(0, 3.05, 0.66), Vector3(1.05, 0.2, 0.3), BARK_DARK)
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(0.28 * s, 2.82, 0.72), Vector3(0.24, 0.14, 0.16), Color("#ffcf7a"))
		pen.tube([Vector3(0.8 * s, 2.0, 0.1), Vector3(1.0 * s, 1.35, 0.45), Vector3(0.35 * s, 1.15, 0.85)], 0.17, 0.14, 5, BARK_PALE)
		for i in 3:
			pen.leaf(Vector3(0.45 * s, 3.6, 0), (PI * 0.5 + 0.4 * float(i)) * s, 0.7, 0.24, 0.5, 0.4, HIGH, 2, 0.6)
	pen.box(Vector3(0, 2.6, 0.78), Vector3(0.22, 0.4, 0.24), BARK_PALE)
	pen.box(Vector3(0, 2.2, 0.74), Vector3(0.5, 0.1, 0.14), CHAR)
	pen.tube([Vector3(0.16, 2.2, 0.8), Vector3(0.42, 2.14, 1.25)], 0.05, 0.08, 5, Color("#a8703c"))
	pen.box(Vector3(0.43, 2.18, 1.27), Vector3(0.12, 0.1, 0.12), EMBER)
	pen.box(Vector3(0, 1.45, 0.82), Vector3(0.36, 0.42, 0.14), SAP)


## Fireflies: tiny glowing motes at `points`, wandering `drift` metres. One draw call.
static func fireflies(points: PackedVector3Array, size := 0.09, drift := 0.35, col := FIREFLY) -> MultiMeshInstance3D:
	return _motes(points, size, drift, col, false)


## Soft round puffs at `points`: smoke. One draw call.
static func puffs(points: PackedVector3Array, size: float, col: Color) -> MultiMeshInstance3D:
	return _motes(points, size, 0.5, col, true)


static func _motes(points: PackedVector3Array, size: float, drift: float, col: Color, soft: bool) -> MultiMeshInstance3D:
	if not _shaders.has(soft):
		var sh := Shader.new()
		sh.code = MOTES % (["", "smoothstep(1.0, 0.15, r) * smoothstep(0.6, 3.0, -VERTEX.z)"] if soft
				else [", blend_add", "(smoothstep(1.0, 0.0, r) * 0.5 + smoothstep(0.4, 0.2, r)) * (0.55 + 0.45 * sin(TIME * (1.5 + seed) + seed * 30.0))"])
		_shaders[soft] = sh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size * (0.8 + 0.4 * fposmod(float(i) * 0.618, 1.0))), points[i]))
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[soft]
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("drift", drift)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How strongly motes or puffs show, 0..1.
static func show(mi: MultiMeshInstance3D, k: float) -> void:
	mi.visible = k > 0.01
	(mi.material_override as ShaderMaterial).set_shader_parameter("show", k)
