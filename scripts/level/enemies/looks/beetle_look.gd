class_name BeetleLook
extends EnemyLook
## Crystal beetle: a horned front plate that shrugs off blows, a crystal back, and a soft,
## glowing tail that is the place to hit.

const CRYSTAL := Color("#b98cff")
const SOFT := Color("#ff9a6a")


func _build(_def: Dictionary) -> void:
	_sphere(0.42, color, Vector3(0, 0.46, 0.05), null, 0.7)
	_box(Vector3(0.74, 0.62, 0.12), color.lightened(0.18), Vector3(0, 0.5, -0.4), Vector3(-14, 0, 0))
	_box(Vector3(0.5, 0.16, 0.16), color.lightened(0.3), Vector3(0, 0.76, -0.42), Vector3(-14, 0, 0))
	_cone(0.09, 0.5, Color("#e2c8ff"), Vector3(0, 0.86, -0.56), Vector3(-50, 0, 0))
	for s: float in [-1.0, 1.0]:
		_eye(0.05, EYE_GLOW, Vector3(0.18 * s, 0.6, -0.5))
		for i in 3:
			_cylinder(0.05, 0.42, accent, Vector3(0.38 * s, 0.2, -0.22 + 0.24 * float(i)), Vector3(0, 0, 40.0 * s))
	for i in 5:
		var a := TAU * float(i) / 5.0
		var c := _cone(0.1, 0.36, CRYSTAL, Vector3(sin(a) * 0.2, 0.88, 0.1 + cos(a) * 0.18), Vector3(cos(a) * 24.0, 0, -sin(a) * 24.0))
		c.material_override = Toon.material(CRYSTAL, false, CRYSTAL * 0.5)
	_part(_soft_mesh(), SOFT, Vector3(0, 0.42, 0.46), Vector3.ZERO, null, false, SOFT * 0.7).name = "Soft"


static func _soft_mesh() -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.36
	sm.radial_segments = 12
	sm.rings = 6
	return sm


func _idle(t: float) -> void:
	_sway.position.y = 0.015 * sin(t * 4.0)
	_sway.rotation.z = deg_to_rad(2.5) * sin(t * 6.0)
