class_name DecoyLook
extends EnemyLook
## Decoy spirit: a pale mask in a drooping mushroom hood, trailing off into mist.


func _build(_def: Dictionary) -> void:
	var robe := _cone(0.3, 0.7, color, Vector3(0, 0.4, 0.04), Vector3(180, 0, 0))
	robe.material_override = Toon.material(color, false, color * 0.35)
	robe.transparency = 0.25
	_sphere(0.22, Color("#f4f0e0"), Vector3(0, 0.72, -0.08), null, 0.4)
	_sphere(0.42, color.darkened(0.25), Vector3(0, 0.94, 0.02), null, 0.4)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		_sphere(0.06, Color("#f7ead0"), Vector3(cos(a) * 0.26, 1.08, sin(a) * 0.26), null, 0.06)
	for s: float in [-1.0, 1.0]:
		_part(_dot(0.05), Color("#1a1420"), Vector3(0.08 * s, 0.74, -0.28), Vector3.ZERO, null, false)
		var hand := _part(_dot(0.08), color.lightened(0.3), Vector3(0.36 * s, 0.5, -0.12), Vector3.ZERO, null, false, color * 0.5)
		hand.name = "Hand"
	_box(Vector3(0.12, 0.025, 0.02), Color("#1a1420"), Vector3(0, 0.61, -0.29))


static func _dot(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	return sm


func _idle(t: float) -> void:
	_sway.position.y = 0.07 * sin(t * 2.0)
	_sway.rotation.z = 0.12 * sin(t * 1.3)
