class_name NestLook
extends EnemyLook
## Spirit nest: a twisted cone of interlocking roots round a pulsing emissive heart, with three
## glowing eyes in the roots. SpiritNest drives the heart's material (its pulse tell) and the
## eyes; the look only breathes the heart's size.

const EYE := Color("#ff6ad5")
const ROOTS := 7

var _heart: MeshInstance3D = null
var _eyes: Array[MeshInstance3D] = []


func _build(_def: Dictionary) -> void:
	_eyes.clear()
	# Roots rise from a ring at the base and lean in toward a point, each twisted round the cone.
	for i in ROOTS:
		var a := TAU * float(i) / float(ROOTS)
		var root := _pivot("Root%d" % i, Vector3(sin(a) * 0.62, 0.0, cos(a) * 0.62))
		root.rotation = Vector3(0.0, a, 0.0)
		_cylinder(0.07, 1.1, color.darkened(0.1 + 0.05 * float(i % 3)), Vector3(0.0, 0.5, -0.2),
				Vector3(-24.0, 0.0, 18.0), root)
		_cylinder(0.05, 0.6, accent, Vector3(0.06, 0.08, 0.06), Vector3(80.0, 0.0, 0.0), root)
	_cone(0.2, 0.5, accent, Vector3(0.0, 1.15, 0.0), Vector3(0.0, 0.0, 8.0))
	_heart = _sphere(0.24, color.lightened(0.2), Vector3(0.0, 0.5, 0.0))
	_heart.name = "Heart"
	for i in 3:
		var a := deg_to_rad(-30.0 + 30.0 * float(i))
		var eye := _eye(0.07, EYE, Vector3(sin(a) * 0.44, 0.4, -cos(a) * 0.4))
		eye.material_override = Toon.material(EYE, false, EYE * 0.4)
		_eyes.append(eye)


func heart() -> MeshInstance3D:
	return _heart


func eyes() -> Array[MeshInstance3D]:
	return _eyes


func _idle(t: float) -> void:
	if _heart != null:
		_heart.scale = Vector3.ONE * (1.0 + 0.12 * sin(t * 4.0))
	_sway.rotation.y = 0.05 * sin(t * 0.6)
