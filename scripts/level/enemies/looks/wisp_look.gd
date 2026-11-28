class_name WispLook
extends EnemyLook
## Lantern wisp: an emissive core inside a translucent outer shell, a flame lick on top, two
## dark eyes, and a 3-particle ember trail (CPUParticles3D).

const CORE := Color("#fff3c4")

var embers: CPUParticles3D = null


func _build(_def: Dictionary) -> void:
	_part(_sphere_mesh(0.17), CORE, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, null, false, CORE)
	var shell := _part(_sphere_mesh(0.32), color, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, null, false, color * 0.35)
	shell.name = "Shell"
	shell.transparency = 0.55
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flame := _cone(0.14, 0.32, color.lightened(0.3), Vector3(0.0, 0.86, 0.04), Vector3(-12.0, 0.0, 0.0))
	flame.material_override = Toon.material(color.lightened(0.3), false, color * 0.5)
	for side: float in [-1.0, 1.0]:
		_part(_sphere_mesh(0.04), Color("#16222a"), Vector3(0.09 * side, 0.52, -0.3), Vector3.ZERO, null, false)
	embers = CPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 3
	embers.lifetime = 0.8
	embers.local_coords = false
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.gravity = Vector3(0.0, 0.6, 0.0)
	embers.initial_velocity_min = 0.1
	embers.initial_velocity_max = 0.3
	embers.color = CORE
	var em := SphereMesh.new()
	em.radius = 0.03
	em.height = 0.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = CORE
	em.material = mat
	embers.mesh = em
	embers.position = Vector3(0.0, 0.4, 0.1)
	_sway.add_child(embers)


func _sphere_mesh(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	return sm


func _idle(t: float) -> void:
	_sway.position.y = 0.06 * sin(t * 2.2)
	_sway.rotation.y = 0.3 * sin(t * 0.9)
