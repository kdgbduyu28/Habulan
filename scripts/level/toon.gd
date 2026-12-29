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
static func painted(outline := true, emission := Color.BLACK) -> ShaderMaterial:
	var key := "painted|%s|%s" % [str(outline), emission.to_html(true)]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("use_paint", true)
	m.set_shader_parameter("emission", emission)
	if outline:
		m.next_pass = outline_material()
	_cache[key] = m
	return m


static var _plain: Dictionary = {}


## `m` without its ink outline (for things so far off that the line is thinner than a pixel), or
## null when it has none.
static func plain(m: Material) -> Material:
	if m == null or m.next_pass == null or m.next_pass != _outline:
		return null
	if not _plain.has(m):
		var twin := m.duplicate() as Material
		twin.next_pass = null
		_plain[m] = twin
	return _plain[m]


## Meshes already joined, by what went into them: ten imps share one.
static var _joined: Dictionary = {}


## Joins the plain pieces standing directly under `n` into one mesh, "Joined": one draw and one
## outline instead of a pair for each. Pieces glowing or unlined alike are joined among themselves.
## Textured pieces, ones with children and those in `keep` are left alone.
static func join(n: Node3D, keep: Array = []) -> void:
	var sets: Dictionary = {}
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or mi.get_child_count() > 0 or mi in keep or not mi.visible:
			continue
		var mat := mi.material_override as ShaderMaterial
		if mat == null or mat.shader != TOON_SHADER or mat.get_shader_parameter("use_tex") == true \
				or mat.get_shader_parameter("use_paint") == true:
			continue
		var look := painted(mat.next_pass != null, mat.get_shader_parameter("emission"))
		if not sets.has(look):
			sets[look] = []
		(sets[look] as Array).append(mi)
	for look: ShaderMaterial in sets:
		var pieces: Array = sets[look]
		if pieces.size() < 2:
			continue
		var made: Array = [look.get_instance_id()]
		for mi: MeshInstance3D in pieces:
			made.append([mi.mesh.get_class(), mi.mesh.get_aabb(), mi.transform, mi.material_override.get_shader_parameter("albedo"),
					mi.mesh.get_instance_id() if mi.mesh is ArrayMesh else 0,
					mi.mesh.top_radius if mi.mesh is CylinderMesh else 0.0])
		var key := made  # arrays are looked up by what is in them
		if not _joined.has(key):
			var pen := MeshPen.new()
			for mi: MeshInstance3D in pieces:
				pen.add_mesh(mi.mesh, mi.transform, mi.material_override.get_shader_parameter("albedo"))
			_joined[key] = pen.commit(null)
		for mi: MeshInstance3D in pieces:
			n.remove_child(mi)
			mi.free()
		var whole := MeshInstance3D.new()
		whole.name = "Joined"
		whole.mesh = _joined[key]
		whole.material_override = look
		n.add_child(whole)
