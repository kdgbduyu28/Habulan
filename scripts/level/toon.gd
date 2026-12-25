class_name Toon
extends RefCounted
## Cached toon material factory. Every placeholder mesh and every KayKit model surface gets
## its look from here.

const TOON_SHADER: Shader = preload("res://assets/shaders/toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://assets/shaders/outline.gdshader")

static var _cache: Dictionary = {}
static var _outline: ShaderMaterial = null


static func outline_material() -> ShaderMaterial:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = OUTLINE_SHADER
	return _outline


static func material(color: Color, outline := true, emission := Color.BLACK) -> ShaderMaterial:
	var key := "%s|%s|%s" % [color.to_html(true), str(outline), emission.to_html(true)]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("emission", emission)
	if outline:
		m.next_pass = outline_material()
	_cache[key] = m
	return m


## A toon material that samples `tex` (a KayKit palette texture) times `tint`. Cached per
## (texture, tint, outline). A null texture gives the flat `material(tint, outline)`.
static func textured(tex: Texture2D, tint := Color.WHITE, outline := true, emission := Color.BLACK) -> ShaderMaterial:
	if tex == null:
		return material(tint, outline, emission)
	var key := "tex:%d|%s|%s|%s" % [tex.get_instance_id(), tint.to_html(true), str(outline), emission.to_html(true)]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("albedo", tint)
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("use_tex", true)
	m.set_shader_parameter("emission", emission)
	if outline:
		m.next_pass = outline_material()
	_cache[key] = m
	return m


## The toon material for a mesh painted corner by corner (see `join`).
static func painted() -> ShaderMaterial:
	if _cache.has("painted"):
		return _cache["painted"]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("use_paint", true)
	m.next_pass = outline_material()
	_cache["painted"] = m
	return m


## Joins the plain outlined pieces standing directly under `n` into one mesh, "Joined": one draw
## and one outline instead of a pair for each. Glowing, textured and unlined pieces are left alone.
static func join(n: Node3D) -> void:
	var pen := MeshPen.new()
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or mi.get_child_count() > 0:
			continue
		var mat := mi.material_override as ShaderMaterial
		if mat == null or mat.shader != TOON_SHADER or mat.next_pass == null \
				or mat.get_shader_parameter("use_tex") == true or mat.get_shader_parameter("use_paint") == true \
				or mat.get_shader_parameter("emission") != Color.BLACK:
			continue
		pen.add_mesh(mi.mesh, mi.transform, mat.get_shader_parameter("albedo"))
		n.remove_child(mi)
		mi.free()
	if pen.size() == 0:
		return
	var joined := MeshInstance3D.new()
	joined.name = "Joined"
	joined.mesh = pen.commit(painted())
	n.add_child(joined)
