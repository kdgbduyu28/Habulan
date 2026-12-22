class_name GroundLook
extends RefCounted
## A themed level's ground, cliff, water and mist materials. They share one small mask texture
## (a texel per grid cell) that tells the shaders where the trail, forest, water and yards are.

const GROUND: Shader = preload("res://assets/shaders/ground.gdshader")
const WATER: Shader = preload("res://assets/shaders/water.gdshader")
const MIST: Shader = preload("res://assets/shaders/mist.gdshader")

var ground: ShaderMaterial
var hills: ShaderMaterial
var water: ShaderMaterial
var mist: ShaderMaterial


static func make(l: LevelLayout, mood: Dictionary) -> GroundLook:
	var g := GroundLook.new()
	var tex := ImageTexture.create_from_image(mask_image(l))
	var metres := Vector2(float(l.width), float(l.depth)) * l.cell
	g.ground = ShaderMaterial.new()
	g.ground.shader = GROUND
	g.ground.set_shader_parameter("mask", tex)
	g.ground.set_shader_parameter("mask_size", metres)
	for key in ["grass_a", "grass_b", "dirt"]:
		g.ground.set_shader_parameter(key, Moods.color(mood, key))
	for key in ["litter", "mud", "rock_a", "rock_b"]:
		if mood.has(key):
			g.ground.set_shader_parameter(key, Moods.color(mood, key))
	g.hills = g.ground.duplicate() as ShaderMaterial
	g.hills.set_shader_parameter("flatten", 0.35)
	g.water = ShaderMaterial.new()
	g.water.shader = WATER
	g.water.set_shader_parameter("mask", tex)
	g.water.set_shader_parameter("mask_size", metres)
	for key in ["deep", "shallow", "foam"]:
		g.water.set_shader_parameter(key, Moods.color(mood, key))
	g.mist = ShaderMaterial.new()
	g.mist.shader = MIST
	g.mist.set_shader_parameter("color", Moods.color(mood, "fog").lightened(0.18))
	return g


## R trail, G forest (walls and the ground beside them), B water, A yards round huts.
static func mask_image(l: LevelLayout) -> Image:
	var img := Image.create(maxi(l.width, 1), maxi(l.depth, 1), false, Image.FORMAT_RGBA8)
	var yards: Dictionary = {}
	for m in l.markers_of("hut") + l.markers_of("well") + l.markers_of("campfire"):
		var at := LayoutValidator.cell_of(m)
		for dr in range(-1, 3):
			for dc in range(-1, 3):
				yards[at + Vector2i(dc, dr)] = true
	for row in l.depth:
		for col in l.width:
			var c := l.cell_at(col, row)
			var piece := str(c.get("piece", ""))
			var trail := bool(c.get("path", false)) or piece == "ramp"
			var wood := 1.0 if piece == "wall" else 0.0
			img.set_pixel(col, row, Color(
					1.0 if trail else 0.0, wood, 1.0 if piece == "water" else 0.0,
					1.0 if yards.has(Vector2i(col, row)) else 0.0))
	return img
