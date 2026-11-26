class_name Toon
extends RefCounted
## Cached toon material factory. Every placeholder mesh gets its look from here.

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
