class_name WispLook
extends EnemyLook
## Lantern wisp: an emissive core inside a translucent outer shell, a flame lick on top, two
## dark eyes, and a 3-particle ember trail (CPUParticles3D).

const CORE := Color("#fff3c4")

var embers: CPUParticles3D = null
## Ribbons of air round a wind wisp (null on the others).
var gusts: Array[MeshInstance3D] = []


func _build(def: Dictionary) -> void:
	if str(def.get("brain", "")) == "wind":
		_wrap_in_wind()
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


## Three open rings, tilted different ways, that wheel round the core.
func _wrap_in_wind() -> void:
	for i in 3:
		var pts := []
		for k in 13:
			var a := TAU * 0.78 * float(k) / 12.0
			var r := 0.42 + 0.05 * float(i) + 0.05 * float(k) / 12.0
			pts.append(Vector3(cos(a) * r, 0.1 * float(k) / 12.0, sin(a) * r))
		var pen := MeshPen.new()
		pen.tube(pts, 0.05, 0.008, 4, color.darkened(0.12 * float(i)))
		var mi := MeshInstance3D.new()
		mi.name = "Gust%d" % i
		mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.3))
		mi.position = Vector3(0.0, 0.34 + 0.14 * float(i), 0.0)
		mi.rotation = Vector3(0.35 - 0.35 * float(i), TAU * float(i) / 3.0, 0.3 * float(i) - 0.3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sway.add_child(mi)
		gusts.append(mi)


func _sphere_mesh(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	return sm


func _idle(t: float) -> void:
	for i in gusts.size():
		gusts[i].rotation.y = TAU * float(i) / 3.0 + t * (2.6 + 0.7 * float(i))
	_sway.position.y = 0.06 * sin(t * 2.2)
	_sway.rotation.y = 0.3 * sin(t * 0.9)
