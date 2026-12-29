class_name KeeperLook
extends EnemyLook
## The crypt keeper: a stooped old man in a long pale coat and a wide salakot, a spade in one hand,
## a lamp in the other and a ring of keys on his belt.

var raise := false
var _spade: Node3D = null
var _lamp: Node3D = null


func _build(_def: Dictionary) -> void:
	var coat := color
	var skirt := _cone(0.36, 0.72, coat, Vector3(0, 0.38, 0))
	(_own_mesh(skirt) as CylinderMesh).top_radius = 0.2
	_capsule(0.21, 0.5, coat.lightened(0.08), Vector3(0, 0.8, -0.02), Vector3(-12, 0, 0))
	_sphere(0.14, Color("#a9b8c0"), Vector3(0, 1.08, -0.12))
	for s: float in [-1.0, 1.0]:
		_eye(0.028, Color("#bff4ff"), Vector3(s * 0.05, 1.08, -0.25))
	_box(Vector3(0.16, 0.13, 0.05), Color("#eef2f2"), Vector3(0, 0.99, -0.23))
	_cone(0.4, 0.2, Color("#d9b26a"), Vector3(0, 1.26, -0.1), Vector3(-8, 0, 0))
	_cylinder(0.24, 0.05, Color("#6a4a30"), Vector3(0, 0.66, 0))
	for i in 3:
		_box(Vector3(0.03, 0.13, 0.02), Color("#ffcf6a"), Vector3(0.16 + 0.04 * i, 0.57, -0.2), Vector3(0, 0, 12.0 * float(i - 1)))
	_spade = _pivot("Spade", Vector3(0.3, 0.86, -0.05))
	_capsule(0.065, 0.36, coat.darkened(0.08), Vector3(0.02, -0.12, -0.08), Vector3(30, 0, 0), _spade)
	_cylinder(0.025, 1.0, Color("#6a4a30"), Vector3(0.06, -0.3, -0.2), Vector3.ZERO, _spade)
	_box(Vector3(0.22, 0.28, 0.04), Color("#9fb0ba"), Vector3(0.06, 0.32, -0.2), Vector3.ZERO, _spade)
	_lamp = _pivot("Lamp", Vector3(-0.3, 0.88, -0.05))
	_capsule(0.065, 0.36, coat.darkened(0.08), Vector3(-0.02, -0.12, -0.08), Vector3(30, 0, 0), _lamp)
	_box(Vector3(0.17, 0.24, 0.17), Color("#d9c8ff"), Vector3(-0.03, -0.42, -0.2), Vector3.ZERO, _lamp).material_override = \
			Toon.material(Color("#d9c8ff"), true, Color("#c9b0ff"))
	_cone(0.14, 0.1, Color("#4a4458"), Vector3(-0.03, -0.25, -0.2), Vector3.ZERO, _lamp)


func _idle(t: float) -> void:
	_sway.position.y = 0.02 * sin(t * 1.6)
	_lamp.rotation.x = lerpf(_lamp.rotation.x, 2.7 if raise else 0.12 * sin(t * 1.6), 0.18)
	_spade.rotation.x = lerpf(_spade.rotation.x, 1.7 if _telling else 0.05 * sin(t * 1.6), 0.2)
