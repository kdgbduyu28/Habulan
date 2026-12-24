class_name CorruptedLook
extends EnemyLook
## The old shapes with the darkness showing through: an imp grown thorns, or a husk split down the
## middle with violet light in the crack. Both have the same violet eyes, so they read as a family.

const VEIN := Color("#e04cff")
const BONE := Color("#d8cbe0")

var husk := false


func _build(def: Dictionary) -> void:
	if husk:
		_capsule(0.4, 0.8, color, Vector3(-0.16, 0.56, 0), Vector3(0, 0, 9))
		_capsule(0.36, 0.7, color.darkened(0.12), Vector3(0.2, 0.52, 0), Vector3(0, 0, -11))
		var crack := _box(Vector3(0.1, 0.92, 0.3), VEIN, Vector3(0.02, 0.72, -0.24), Vector3(0, 0, 4))
		crack.material_override = Toon.material(VEIN, false, VEIN)
		for i in 5:
			var a := TAU * float(i) / 5.0 + 0.3
			_cone(0.09, 0.42, accent, Vector3(sin(a) * 0.36, 0.14, cos(a) * 0.36), Vector3(rad_to_deg(cos(a)) * 0.9 + 180, 0, -rad_to_deg(sin(a)) * 0.9))
		for s: float in [-1.0, 1.0]:
			_cone(0.1, 0.5, accent, Vector3(0.34 * s, 1.08, 0.05), Vector3(-8, 0, -34.0 * s))
			_eye(0.07, VEIN, Vector3(0.18 * s, 0.98, -0.36))
			var arm := _pivot("Arm", Vector3(0.44 * s, 0.76, 0))
			_capsule(0.11, 0.56, color.darkened(0.2), Vector3(0.05 * s, -0.22, -0.08), Vector3(20, 0, 10.0 * s), arm)
			_sphere(0.17, accent, Vector3(0.09 * s, -0.5, -0.17), arm)
		return
	_capsule(0.24, 0.62, color, Vector3(0, 0.36, 0.04), Vector3(-30, 0, 0))
	for i in 4:  # thorns down the back
		_cone(0.06, 0.24, BONE, Vector3(0, 0.72 - 0.14 * float(i), 0.2 + 0.05 * float(i % 2)), Vector3(62.0 + 10.0 * float(i), 0, 0))
	for s: float in [-1.0, 1.0]:
		_capsule(0.07, 0.3, accent, Vector3(0.13 * s, 0.13, 0.05))
		_capsule(0.055, 0.44, color.darkened(0.2), Vector3(0.28 * s, 0.34, -0.16), Vector3(-48, 0, 14.0 * s))
		_cone(0.05, 0.2, BONE, Vector3(0.32 * s, 0.2, -0.36), Vector3(-100, 0, 0))
	var head := _pivot("Head", Vector3(0, 0.8, -0.14))
	_sphere(0.32, color.lightened(0.05), Vector3.ZERO, head)
	for s: float in [-1.0, 1.0]:
		_cone(0.075, 0.42, BONE, Vector3(0.17 * s, 0.34, 0.05), Vector3(24, 0, -30.0 * s), head)
		_eye(0.075, VEIN, Vector3(0.12 * s, 0.03, -0.28), head)
	var grin := _box(Vector3(0.26, 0.05, 0.03), VEIN, Vector3(0, -0.14, -0.29), Vector3.ZERO, head)
	grin.material_override = Toon.material(VEIN, false, VEIN)


func _idle(t: float) -> void:
	_sway.position.y = 0.0 if husk else 0.05 * absf(sin(t * 7.0))
	_sway.rotation.z = deg_to_rad(5.0 if husk else 4.0) * sin(t * (1.6 if husk else 3.4))
	_sway.position.x = 0.012 * sin(t * 31.0)  # never quite still
