class_name WraithLook
extends EnemyLook
## Bell wraith: a shroud with nothing in it but a cracked bronze bell, which swings before it tolls.

var swing := false
var _bell: Node3D = null


func _build(_def: Dictionary) -> void:
	_sphere(0.26, color, Vector3(0, 0.95, 0), null, 0.5)
	for i in 7:
		var a := TAU * (float(i) + 0.5) / 7.0
		if i == 5 or i == 4:  # open at the front, where the bell hangs
			continue
		_box(Vector3(0.24, 0.72, 0.04), color.darkened(0.1 * float(i % 2)), Vector3(cos(a) * 0.27, 0.56, sin(a) * 0.27), Vector3(-8.0 * sin(a), 90.0 - rad_to_deg(a), 0))
	for s: float in [-1.0, 1.0]:
		_eye(0.04, Color("#ffd98a"), Vector3(s * 0.09, 0.98, -0.24))
	_bell = _pivot("Bell", Vector3(0, 0.76, -0.08))
	var bronze := Color("#d99a42")
	var cup := _cone(0.24, 0.36, bronze, Vector3(0, -0.2, 0), Vector3.ZERO, _bell)
	(_own_mesh(cup) as CylinderMesh).top_radius = 0.12
	cup.material_override = Toon.material(bronze, true, bronze * 0.45)
	_cylinder(0.26, 0.06, bronze.lightened(0.15), Vector3(0, -0.38, 0), Vector3.ZERO, _bell)
	_sphere(0.06, Color("#fff0c0"), Vector3(0, -0.44, 0), _bell)
	_box(Vector3(0.03, 0.24, 0.02), Color("#3a2616"), Vector3(0.05, -0.24, -0.2), Vector3(0, 0, 18), _bell)


func _idle(t: float) -> void:
	_sway.position.y = 0.07 * sin(t * 2.0)
	_bell.rotation.x = (0.75 * sin(t * 13.0)) if swing else 0.1 * sin(t * 2.0)
	_sway.rotation.y = 0.2 * sin(t * 0.8)
