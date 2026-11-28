class_name HuskLook
extends EnemyLook
## Root husk: a wide, lumpy trunk of three stacked capsules in bark tint on four bent root legs,
## a hollow dark mouth and moss tufts. The elite has a red-ember emissive crack band.

const MOSS := Color("#5e8a3a")
const EMBER := Color("#ff5a1f")


func _build(def: Dictionary) -> void:
	_capsule(0.44, 0.72, color, Vector3(0.0, 0.48, 0.0))
	_capsule(0.38, 0.6, color.lightened(0.06), Vector3(0.05, 0.78, -0.02), Vector3(0.0, 0.0, 8.0))
	_capsule(0.3, 0.46, color.darkened(0.08), Vector3(-0.03, 1.0, 0.0), Vector3(0.0, 0.0, -6.0))
	# Four root legs, each bent: an upper piece angled out and a lower piece angled down.
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		var out := Vector3(sin(a), 0.0, cos(a))
		var yaw := rad_to_deg(a)
		var leg := _pivot("Root%d" % i, out * 0.3 + Vector3(0.0, 0.2, 0.0))
		leg.rotation_degrees = Vector3(0.0, yaw, 0.0)
		_cylinder(0.08, 0.32, accent, Vector3(0.0, 0.02, 0.12), Vector3(60.0, 0.0, 0.0), leg)
		_cylinder(0.065, 0.24, accent, Vector3(0.0, -0.12, 0.3), Vector3(15.0, 0.0, 0.0), leg)
	# Hollow mouth.
	_box(Vector3(0.34, 0.14, 0.06), Color("#120c08"), Vector3(0.0, 0.92, -0.36))
	# Moss tufts on the shoulders and crown.
	_sphere(0.12, MOSS, Vector3(0.25, 1.06, 0.08), null, 0.16)
	_sphere(0.1, MOSS, Vector3(-0.22, 1.12, -0.05), null, 0.14)
	_sphere(0.09, MOSS, Vector3(0.0, 1.26, 0.04), null, 0.12)
	if bool(def.get("elite", false)):
		var band := TorusMesh.new()
		band.inner_radius = 0.4
		band.outer_radius = 0.47
		var mi := _part(band, EMBER, Vector3(0.05, 0.7, -0.02), Vector3.ZERO, null, false, EMBER)
		mi.name = "EmberBand"


func _idle(t: float) -> void:
	_sway.rotation.z = deg_to_rad(4.0) * sin(t * 1.1)  # a slow, heavy rock
	_sway.position.y = 0.0
