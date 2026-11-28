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
