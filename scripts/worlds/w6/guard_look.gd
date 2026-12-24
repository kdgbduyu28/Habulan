class_name GuardLook
extends EnemyLook
## Shadow guard: plate armour with nobody in it, a tall kalasag held in front and a short spear.
## The shield visibly swings aside whenever the front is open.

const GLOW := Color("#b04cff")
const EDGE := Color("#8a7a9c")

var _shield: Node3D = null
var _spear: Node3D = null
var _legs: Array[Node3D] = []
var _state := "idle"


func _build(_def: Dictionary) -> void:
	_legs.clear()
	_capsule(0.21, 0.5, color, Vector3(0, 0.62, 0))
	_box(Vector3(0.44, 0.3, 0.3), color.lightened(0.08), Vector3(0, 0.7, 0))
	_box(Vector3(0.3, 0.05, 0.04), GLOW, Vector3(0, 0.62, -0.16)).material_override = Toon.material(GLOW, false, GLOW)
	for s: float in [-1.0, 1.0]:
		_sphere(0.14, color.lightened(0.12), Vector3(0.28 * s, 0.82, 0), null, 0.2)
		_cone(0.05, 0.16, EDGE, Vector3(0.32 * s, 0.93, 0), Vector3(0, 0, -30.0 * s))
		var leg := _pivot("Leg", Vector3(0.12 * s, 0.4, 0))
		_capsule(0.08, 0.4, color.darkened(0.15), Vector3(0, -0.18, 0), Vector3.ZERO, leg)
		_box(Vector3(0.15, 0.09, 0.24), EDGE.darkened(0.3), Vector3(0, -0.36, -0.03), Vector3.ZERO, leg)
		_legs.append(leg)
	_cylinder(0.15, 0.26, color.lightened(0.05), Vector3(0, 1.0, 0))
	_cone(0.17, 0.2, color.lightened(0.1), Vector3(0, 1.21, 0))
	_box(Vector3(0.22, 0.05, 0.05), GLOW, Vector3(0, 1.02, -0.14)).material_override = Toon.material(GLOW, false, GLOW)
	_shield = _pivot("Shield", Vector3(-0.3, 0.62, -0.1))
	_box(Vector3(0.5, 0.84, 0.07), color.darkened(0.1), Vector3(0.2, 0, -0.24), Vector3.ZERO, _shield)
	_box(Vector3(0.36, 0.68, 0.05), EDGE.darkened(0.25), Vector3(0.2, 0, -0.27), Vector3.ZERO, _shield)
	for s: float in [-1.0, 1.0]:  # the kalasag's pronged top and bottom
		for k: float in [-0.17, 0.0, 0.17]:
			_cone(0.07, 0.22, EDGE, Vector3(0.2 + k, 0.5 * s, -0.24), Vector3(0 if s > 0 else 180, 0, 0), _shield)
	_sphere(0.09, GLOW, Vector3(0.2, 0.05, -0.31), _shield).material_override = Toon.material(GLOW, false, GLOW)
	_spear = _pivot("Spear", Vector3(0.32, 0.66, 0))
	_cylinder(0.025, 1.1, Color("#4a3a52"), Vector3(0, 0, -0.2), Vector3(90, 0, 0), _spear)
	_cone(0.07, 0.26, EDGE.lightened(0.3), Vector3(0, 0, -0.86), Vector3(-90, 0, 0), _spear)


func pose(s: String) -> void:
	_state = s


func _idle(t: float) -> void:
	var walk := 28.0 * sin(t * 7.0) if _state == "chase" else 0.0
	_legs[0].rotation_degrees.x = walk
	_legs[1].rotation_degrees.x = -walk
	_sway.position.y = 0.02 * absf(sin(t * 7.0)) if _state == "chase" else 0.0
	var open := _state == "stagger" or _state == "recover" or _state == "attack"
	_shield.rotation_degrees.y = lerpf(_shield.rotation_degrees.y, 82.0 if open else 0.0, 0.2)
	_shield.position.y = lerpf(_shield.position.y, 0.42 if _state == "stagger" else 0.62, 0.2)
	_spear.position.z = lerpf(_spear.position.z, 0.36 if _state == "windup" else (-0.5 if _state == "attack" else 0.0), 0.35)
	_sway.rotation_degrees.x = lerpf(_sway.rotation_degrees.x, -24.0 if _state == "stagger" else 0.0, 0.15)
