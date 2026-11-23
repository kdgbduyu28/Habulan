class_name Rig
extends Node2D
## A cut-out puppet assembled from the sprite parts in assets/sprites/<rig_id>/ and
## the layout in data/rigs.json (see Db.rigs()). Source art faces right.
##
## Rig-space units are source-sheet pixels; the whole puppet hangs under `visual`,
## which carries the rig's scale and the left/right facing. Origin = the feet centre
## for ground rigs, the body centre for flyers. Parts missing on disk (the cutter
## has not run yet) fall back to a coloured rounded rectangle of the same size.
## No gameplay logic here: RigAnimator moves the parts.

const SPRITE_DIR := "res://assets/sprites/"

const _FLASH_CODE := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	// COLOR is already vertex colour (modulate) x texture here; just blend to white.
	COLOR = vec4(mix(COLOR.rgb, vec3(1.0), flash), COLOR.a);
}
"""

static var _flash_shader: Shader

var rig_id := ""
## Holds every part; carries the rig scale, facing and (while dying) the fall.
var visual: Node2D
var animator: RigAnimator

var _def: Dictionary = {}
var _parts: Dictionary = {}
var _muzzle := Vector2.ZERO
var _base_scale := 1.0
var _facing := 1
var _flash_mat: ShaderMaterial


static func build(id: String) -> Rig:
	var rig := Rig.new()
	rig._setup(id)
	return rig


func _setup(id: String) -> void:
	rig_id = id
	name = "Rig_" + id
	_def = Db.rigs().get(id, {})
	if _def.is_empty():
		push_error("Rig: unknown rig id '%s'" % id)
	_base_scale = float(_def.get("scale", 1.0))
	_muzzle = _vec(_def.get("muzzle", [0, 0]))

	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = _FLASH_CODE
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = _flash_shader

	visual = Node2D.new()
	visual.name = "Visual"
	visual.scale = Vector2(_base_scale, _base_scale)
	add_child(visual)

	for p in _def.get("parts", []):
		var pname := str(p.name)
		var spr := Sprite2D.new()
		spr.name = pname
		spr.centered = false
		spr.texture = _texture_for(pname, p.rect)
		spr.offset = -_vec(p.pivot)
		spr.position = _vec(p.pos)
		spr.z_index = int(p.get("z", 0))
		spr.material = _flash_mat
		var parent_name := str(p.get("parent", ""))
		var parent: Node = _parts.get(parent_name, visual) if parent_name != "" else visual
		parent.add_child(spr)
		_parts[pname] = spr

	animator = RigAnimator.new()
	animator.name = "Animator"
	add_child(animator)
	animator.bind(self)


## The Sprite2D of a part ("body", "head", "arm", "leg_front", "leg_back", "legs",
## "wing_back", "wing_front", "wings"), or null when this rig has no such part.
func part(part_name: String) -> Sprite2D:
	return _parts.get(part_name) as Sprite2D


func part_names() -> Array:
	return _parts.keys()


## Where shots / bites leave from, in world space (follows facing and scale).
func muzzle_global() -> Vector2:
	return visual.to_global(_muzzle)


## 1 = facing right (as drawn), -1 = facing left. Any other value is its sign.
func set_facing(dir: int) -> void:
	if dir == 0:
		return
	_facing = 1 if dir > 0 else -1
	visual.scale.x = _base_scale * _facing


func facing() -> int:
	return _facing


func tint(c: Color) -> void:
	visual.modulate = c


## Distance from the origin down to the lowest pixel, in world px (0 for ground rigs).
func foot_offset() -> float:
	return float(_def.get("foot_y", 0.0)) * _base_scale


## 0..1 white overlay on every part (hurt flash).
func set_flash(amount: float) -> void:
	_flash_mat.set_shader_parameter("flash", clampf(amount, 0.0, 1.0))


func play(state: String) -> void:
	animator.play(state)


func _texture_for(part_name: String, rect: Array) -> Texture2D:
	var path := "%s%s/%s.png" % [SPRITE_DIR, rig_id, part_name]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	var key := "%s/%s" % [rig_id, part_name]
	if not _placeholder_cache.has(key):
		_placeholder_cache[key] = _placeholder(part_name, Vector2i(int(rect[2]), int(rect[3])))
	return _placeholder_cache[key]


## Placeholder textures by "rig_id/part": built once, shared by every spawn.
static var _placeholder_cache := {}


static func _placeholder(part_name: String, size: Vector2i) -> Texture2D:
	var img := Image.create(maxi(size.x, 2), maxi(size.y, 2), false, Image.FORMAT_RGBA8)
	var fill := Color.from_hsv(float(part_name.hash() % 360) / 360.0, 0.5, 0.85, 0.9)
	var edge := fill.darkened(0.45)
	var w := img.get_width()
	var h := img.get_height()
	var rad := minf(w, h) * 0.3
	for y in h:
		for x in w:
			# Distance outside the rounded rectangle (<= 0 inside).
			var dx := maxf(absf(x + 0.5 - w * 0.5) - (w * 0.5 - rad), 0.0)
			var dy := maxf(absf(y + 0.5 - h * 0.5) - (h * 0.5 - rad), 0.0)
			var d := sqrt(dx * dx + dy * dy) - rad
			if d <= -2.0:
				img.set_pixel(x, y, fill)
			elif d <= 0.0:
				img.set_pixel(x, y, edge)
	return ImageTexture.create_from_image(img)


static func _vec(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))
