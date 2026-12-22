class_name WorldSky
extends RefCounted
## Builds a mood's sky dome, environment and key light.

const DOME_SHADER: Shader = preload("res://assets/shaders/sky_dome.gdshader")


## [WorldEnvironment "Environment", DirectionalLight3D "moon", MeshInstance3D "SkyDome"].
static func build(mood: Dictionary) -> Array[Node]:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Moods.color(mood, "horizon")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Moods.color(mood, "ambient")
	env.ambient_light_energy = float(mood.ambient_energy)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Moods.color(mood, "fog")
	env.fog_depth_begin = float(mood.fog_begin)
	env.fog_depth_end = float(mood.fog_end)
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env

	var moon := DirectionalLight3D.new()
	moon.name = "moon"
	moon.light_color = Moods.color(mood, "light")
	moon.light_energy = float(mood.light_energy)
	moon.shadow_enabled = true
	# Two cascades (one on the low profile): each one draws the whole forest again.
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Display.profile() == "low" \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 30.0 if Display.profile() == "low" else 42.0
	var from := Moods.sky_dir(float(mood.light_yaw), float(mood.light_up))
	moon.basis = Basis.looking_at(-from, Vector3.UP)

	return [we, moon, dome(mood)]


static func dome(mood: Dictionary) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = DOME_SHADER
	for key in ["zenith", "mid", "horizon", "mountain", "cloud"]:
		mat.set_shader_parameter(key, Moods.color(mood, key))
	mat.set_shader_parameter("moon_color", Moods.color(mood, "moon"))
	mat.set_shader_parameter("moon_dir", Moods.sky_dir(float(mood.moon_yaw), float(mood.moon_up)))
	mat.set_shader_parameter("moon_size", float(mood.moon_size))
	mat.set_shader_parameter("stars", float(mood.stars))
	mat.set_shader_parameter("cloud_cover", float(mood.cover))
	mat.set_shader_parameter("volcano_yaw", deg_to_rad(float(mood.volcano_yaw)))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 16
	var mi := MeshInstance3D.new()
	mi.name = "SkyDome"
	mi.mesh = ball
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader pins the sphere to the camera, so its real bounds mean nothing.
	mi.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	return mi
