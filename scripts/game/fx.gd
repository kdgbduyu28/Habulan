class_name Fx
extends RefCounted
## Small throwaway effects: damage numbers, rings, flashes.

static var _font: Font


static func font() -> Font:
	if _font == null and ResourceLoader.exists("res://assets/fonts/lilita_one.ttf"):
		_font = load("res://assets/fonts/lilita_one.ttf")
	return _font


static func damage_number(parent: Node, at: Vector3, amount: int, crit: bool, color := Color.WHITE) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = str(amount) + ("!" if crit else "")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0016 if crit else 0.0012
	l.font_size = 42
	l.outline_size = 10
	l.modulate = Color("#ffd24a") if crit else color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	if font() != null:
		l.font = font()
	parent.add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 1.6, randf_range(-0.2, 0.2))
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.2, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)


static func float_text(parent: Node, at: Vector3, text: String, color: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 40
	l.outline_size = 10
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	if font() != null:
		l.font = font()
	parent.add_child(l)
	l.global_position = at + Vector3(0, 2.2, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.0, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.6)
	tw.tween_callback(l.queue_free)


## A flat expanding ring on the ground (skill area feedback).
static func ring(parent: Node, at: Vector3, radius: float, color: Color, time := 0.35) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 4
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.no_depth_test = false
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = at + Vector3(0, 0.08, 0)
	mi.scale = Vector3(0.2, 0.05, 0.2) * radius
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.05 * radius, radius), time).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, time).set_delay(time * 0.4)
	tw.chain().tween_callback(mi.queue_free)


## A filled disc that lingers (fire trail, arrow rain zone).
static func disc(parent: Node, at: Vector3, radius: float, color: Color, time: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.02
	cyl.radial_segments = 24
	cyl.rings = 1
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = at + Vector3(0, 0.05, 0)
	var tw := mi.create_tween()
	tw.tween_interval(maxf(time - 0.3, 0.0))
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(mi.queue_free)
	return mi


## A short-lived glowing line (lightning, falling bolts).
static func line(parent: Node, a: Vector3, b: Vector3, color: Color, time := 0.15) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var steps := 6
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		if i > 0 and i < steps:
			p += Vector3(randf_range(-0.25, 0.25), randf_range(-0.2, 0.2), randf_range(-0.25, 0.25))
		im.surface_add_vertex(p)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, time)
	tw.tween_callback(mi.queue_free)


## Brief white flash on a tinted model.
static func flash(mat: ShaderMaterial, node: Node) -> void:
	if mat == null or node == null or not node.is_inside_tree():
		return
	mat.set_shader_parameter("flash", 0.8)
	var tw := node.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("flash", v), 0.8, 0.0, 0.15)
