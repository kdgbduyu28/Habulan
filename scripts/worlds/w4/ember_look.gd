class_name EmberLook
extends EnemyLook
## Ember sprite: a coal with a cross little face, wrapped in flame. Put out, only the coal and a
## curl of smoke are left.

var flame: Node3D = null
var smoke: Node3D = null


func _build(_def: Dictionary) -> void:
	_sphere(0.3, Color("#3a2620"), Vector3(0, 0.5, 0), null, 0.56)
	for s: float in [-1.0, 1.0]:
		_eye(0.07, Color("#fff0a0"), Vector3(0.11 * s, 0.54, -0.26))
		_box(Vector3(0.15, 0.04, 0.05), Color("#1c1210"), Vector3(0.12 * s, 0.64, -0.27), Vector3(0, 0, 20.0 * s))
		_capsule(0.045, 0.2, Color("#3a2620"), Vector3(0.3 * s, 0.42, -0.06), Vector3(0, 0, 40.0 * s))
	flame = _pivot("Flame", Vector3(0, 0.5, 0.05))
	for i in 7:
		var a := TAU * float(i) / 7.0
		_part(_cone_mesh(0.14, 0.62), color, Vector3(cos(a) * 0.2, 0.26, sin(a) * 0.2), Vector3(rad_to_deg(sin(a)) * 0.25, 0, -rad_to_deg(cos(a)) * 0.25), flame, false, color)
	_part(_cone_mesh(0.2, 0.95), accent, Vector3(0, 0.42, 0.06), Vector3.ZERO, flame, false, accent)
	smoke = _pivot("Smoke", Vector3(0, 0.8, 0))
	for i in 3:
		_sphere(0.09 + 0.03 * float(i), Color("#7a706a"), Vector3(0.05 * sin(2.0 * float(i)), 0.14 * float(i), 0), smoke, 0.16)
	smoke.visible = false


static func _cone_mesh(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 6
	m.rings = 1
	return m


func set_lit(on: bool) -> void:
	flame.visible = on
	smoke.visible = not on


func _idle(t: float) -> void:
	flame.scale = Vector3(1.0 + 0.08 * sin(t * 17.0), 1.0 + 0.16 * sin(t * 13.0), 1.0 + 0.08 * cos(t * 15.0))
	smoke.position.y = 0.8 + 0.06 * sin(t * 2.0)
	_sway.position.y = 0.07 * absf(sin(t * 4.0))


## The same stance in every state.
func pose(_p: String) -> void:
	pass
