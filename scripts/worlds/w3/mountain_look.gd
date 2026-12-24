class_name MountainLook
extends RefCounted
## World 3's plants and set pieces: pines, cogon grass, bare rock, cairns, carved stones, prayer
## flags and falling water. Visual only and seeded.

const ROCK := Color("#7f7d7c")
const ROCK_DARK := Color("#5d5c60")
const PINE_LOW := Color("#244238")
const PINE_HIGH := Color("#4d7d52")
const FALLS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() {
	float x = UV.x * 14.0;
	float col = floor(x);
	float h = fract(sin(col * 91.7) * 4375.5);
	float s = fract(UV.y * (2.0 + h) - TIME * (0.9 + 0.5 * h) + h);
	float streak = smoothstep(0.55, 0.95, s) * (0.6 + 0.4 * h);
	ALBEDO = mix(vec3(0.42, 0.66, 0.78), vec3(0.96, 0.99, 1.0), clamp(streak + smoothstep(0.86, 1.0, UV.y), 0.0, 1.0));
	ALPHA = 0.9 * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
}
"""

static var _falls: ShaderMaterial = null


static func _pine(pen: MeshPen, rng: RandomNumberGenerator, h: float, lean: float) -> void:
	pen.tube([Vector3(0, -0.2, 0), Vector3(lean * 0.4, h * 0.5, 0), Vector3(lean, h, 0)], 0.2, 0.05, 6, Color("#5f4635"))
	var tiers := 5
	for i in tiers:
		var k := float(i) / float(tiers - 1)
		var y := lerpf(h * 0.36, h * 0.98, k)
		var r := lerpf(1.35, 0.32, k)
		pen.blob(Vector3(lean * y / h + rng.randf_range(-0.12, 0.12), y, rng.randf_range(-0.12, 0.12)), Vector3(r, 0.42 + 0.12 * (1.0 - k), r),
				PINE_LOW, PINE_HIGH, rng, 0.2, 0.3, 8, 3)


static func draw(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"pine":
			_pine(pen, rng, 5.4, 0.3)
		"pine_far":  # in the haze: three plain cones on a stick
			pen.tube([Vector3(0, -0.2, 0), Vector3(0, 2.4, 0)], 0.16, 0.12, 4, Color("#5f4635"))
			for i in 3:
				var y := 1.5 + 1.35 * float(i)
				pen.tube([Vector3(0, y, 0), Vector3(0, y + 2.1, 0)], 1.35 - 0.33 * float(i), 0.05, 6, PINE_LOW.lerp(PINE_HIGH, 0.25 + 0.25 * float(i)))
		"pine_tall":
			_pine(pen, rng, 7.6, -0.45)
		"rock_spire":
			for i in 3:
				var at := Vector3(0.7 * cos(2.1 * float(i)), 0, 0.7 * sin(2.1 * float(i))) * (0.0 if i == 0 else 1.0)
				var h := 3.4 if i == 0 else rng.randf_range(1.2, 2.0)
				pen.blob(at + Vector3(0, h * 0.42, 0), Vector3(0.75 if i == 0 else 0.55, h * 0.62, 0.7 if i == 0 else 0.5), ROCK_DARK, Color("#a09c96"), rng, 0.2, 0.0, 7, 5)
		"cogon":  # tall pale grass with silver plumes
			for i in 12:
				var a := rng.randf() * TAU
				pen.leaf(Vector3(cos(a), 0, sin(a)) * rng.randf() * 0.25, a, rng.randf_range(0.2, 0.36), 0.05, rng.randf_range(0.6, 1.0), 0.1, Color("#a3a45c"), 2, 0.9)
			for i in 3:
				var top := Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.95, 1.2), rng.randf_range(-0.25, 0.25))
				pen.tube([top * Vector3(0.3, 0, 0.3), top], 0.012, 0.01, 3, Color("#b9b06a"), 0.0, 0.8)
				pen.blob(top, Vector3(0.05, 0.16, 0.05), Color("#d8cfb0"), Color("#fbf5e4"), rng, 0.1, 0.8, 5, 3)
		"everlasting":  # the yellow strawflowers sold on mountain roads
			for i in 6:
				var at := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.16, 0.3), rng.randf_range(-0.3, 0.3))
				pen.tube([at * Vector3(1, 0, 1), at], 0.012, 0.01, 3, Color("#6f8a55"), 0.0, 0.4)
				pen.blob(at, Vector3(0.07, 0.05, 0.07), Color("#d8901c"), Color("#ffdf5a"), rng, 0.08, 0.4, 6, 3)
		_:
			return false
	return true


static func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	match kind:
		"menhir":
			pen.blob(Vector3(0, 1.45, 0), Vector3(0.78, 1.75, 0.62), ROCK_DARK, Color("#a6a29a"), rng, 0.07, 0.0, 9, 6)
			for y: float in [1.1, 1.7, 2.3]:  # a carved horse-eye spiral
				for i in 7:
					var a := TAU * float(i) / 7.0
					pen.box(Vector3(cos(a) * 0.2, y + sin(a) * 0.2, 0.62), Vector3(0.08, 0.08, 0.16), Color("#e0a526"))
		"horse_statue":
			pen.box(Vector3(0, 0.3, 0), Vector3(3.2, 0.6, 3.2), ROCK_DARK)
			pen.box(Vector3(0, 0.75, 0), Vector3(2.4, 0.4, 2.4), ROCK)
			for s: float in [-1.0, 1.0]:
				pen.tube([Vector3(0.42 * s, 0.9, 0.1), Vector3(0.46 * s, 1.7, -0.25), Vector3(0.3 * s, 2.5, 0.05)], 0.2, 0.26, 6, ROCK)
				pen.tube([Vector3(0.6 * s, 3.9, 0), Vector3(1.0 * s, 3.2, 0.3), Vector3(0.35 * s, 2.7, 0.75)], 0.17, 0.13, 6, ROCK)
			pen.blob(Vector3(0, 3.3, 0), Vector3(0.72, 1.05, 0.5), ROCK_DARK, Color("#a09c96"), rng, 0.05, 0.0, 9, 5)
			pen.tube([Vector3(0, 4.1, 0), Vector3(0, 4.8, 0.15), Vector3(0, 5.1, 0.75), Vector3(0, 4.8, 1.3)], 0.36, 0.2, 7, Color("#96928c"))
			for i in 5:
				pen.box(Vector3(0, 5.25 - 0.32 * float(i), -0.05 - 0.09 * float(i)), Vector3(0.14, 0.4, 0.4), ROCK_DARK, Basis(Vector3.RIGHT, 0.5))
		"stone_arch":
			for s: float in [-1.0, 1.0]:
				for i in 4:
					pen.box(Vector3(1.55 * s + rng.randf_range(-0.06, 0.06), 0.45 + 0.9 * float(i), 0), Vector3(0.95, 0.88, 1.1), ROCK.lerp(ROCK_DARK, rng.randf()), Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)))
			pen.box(Vector3(0, 3.95, 0), Vector3(4.4, 0.7, 1.2), ROCK_DARK)
		"cairn":
			for i in 5:
				var r := 0.46 - 0.08 * float(i)
				pen.blob(Vector3(rng.randf_range(-0.05, 0.05), 0.16 + 0.24 * float(i), rng.randf_range(-0.05, 0.05)), Vector3(r, 0.15, r * 0.9), ROCK_DARK, Color("#b0aca4"), rng, 0.12, 0.0, 7, 3)
			pen.box(Vector3(0, 1.42, 0), Vector3(0.2, 0.26, 0.2), Color("#ffcf7a"))
			pen.box(Vector3(0, 1.58, 0), Vector3(0.3, 0.06, 0.3), Color("#5b4028"))
		"prayer_flags":
			for s: float in [-1.0, 1.0]:
				pen.tube([Vector3(1.9 * s, 0, 0), Vector3(1.95 * s, 3.4, 0)], 0.07, 0.05, 5, Color("#6b4a30"))
			for i in 9:
				var x := -1.7 + 0.425 * float(i)
				var y := 3.25 - 0.55 * (1.0 - pow(x / 1.8, 2.0))
				pen.box(Vector3(x, y - 0.24, 0.05), Vector3(0.32, 0.42, 0.03), [Color("#c8372d"), Color("#e0a526"), Color("#f5efe0"), Color("#3a78b8"), Color("#5aa84a")][i % 5], Basis(Vector3.RIGHT, 0.35))
				pen.box(Vector3(x, y, 0), Vector3(0.44, 0.03, 0.03), Color("#d8b77a"))
		_:
			return false
	return true


## Falling water `span` metres wide down a cliff, looking toward +Z, with foam at its foot.
static func waterfall(span: float) -> Node3D:
	if _falls == null:
		_falls = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = FALLS
		_falls.shader = sh
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(span, 11.0)
	mi.mesh = qm
	mi.position = Vector3(0, 4.6, span * 0.5 + 0.25)
	mi.material_override = _falls
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	pen.blob(Vector3(0, 4.4, -0.4), Vector3(span * 0.62, 5.6, span * 0.5), ROCK_DARK, Color("#8f8b86"), rng, 0.1, 0.0, 10, 6)
	for i in 9:
		pen.blob(Vector3(lerpf(-0.5, 0.5, float(i) / 8.0) * span, -0.35, span * 0.5 + 0.4 + 0.2 * float(i % 2)), Vector3(0.45, 0.24, 0.4), Color("#cfe6ee"), Color.WHITE, rng, 0.2, 0.0, 6, 3)
	var rock := MeshInstance3D.new()
	rock.mesh = pen.commit(Flora.material(Color.WHITE))
	n.add_child(rock)
	return n
