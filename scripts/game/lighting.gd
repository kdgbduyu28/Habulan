class_name Lighting
extends RefCounted
## Environment + key light for the two kinds of places. Shadows follow the quality profile.


static func add_to(parent: Node3D, kind: String, accent := "") -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = Display.shadows_enabled()
	sun.directional_shadow_max_distance = 40.0
	if kind == "overworld":
		env.background_color = Color("#8fb7c9")
		env.ambient_light_color = Color("#d9d0c0")
		env.ambient_light_energy = 0.75
		env.fog_enabled = true
		env.fog_light_color = Color("#a9c3cf")
		env.fog_density = 0.006
		sun.light_color = Color("#fff1d6")
		sun.light_energy = 1.15
		sun.rotation_degrees = Vector3(-50, -30, 0)
	else:
		env.background_color = Color("#0c0809")
		env.ambient_light_color = Db.hex_color(accent, Color("#6a5a70")).darkened(0.35)
		env.ambient_light_energy = 0.55
		sun.light_color = Color("#9aa8d8")
		sun.light_energy = 0.45
		sun.rotation_degrees = Vector3(-65, 20, 0)
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	parent.add_child(sun)


static func torch_light(parent: Node3D, at: Vector3, color := Color("#ffb36b")) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 1.6
	l.omni_range = 9.0
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = at
	return l
