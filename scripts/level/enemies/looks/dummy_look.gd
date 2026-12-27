class_name DummyLook
extends EnemyLook
## The practice yard's straw dummy: a post with a bound straw body, a cross-arm and a sack head
## under a salakot. A sparring one holds a stick. Look units: 1.1 tall, face toward -Z.

const WOOD := Color("#6b4a2f")
const ROPE := Color("#8a5a33")
const SACK := Color("#d9c08a")

var armed := false


func _build(_def: Dictionary) -> void:
	_cylinder(0.05, 0.36, WOOD, Vector3(0.0, 0.18, 0.0))
	_cylinder(0.26, 0.05, WOOD.darkened(0.2), Vector3(0.0, 0.025, 0.0))
	_capsule(0.17, 0.52, color, Vector3(0.0, 0.52, 0.0))
	for y: float in [0.38, 0.54, 0.68]:
		_cylinder(0.178, 0.035, ROPE, Vector3(0.0, y, 0.0))
	_cylinder(0.035, 0.74, WOOD, Vector3(0.0, 0.66, 0.0), Vector3(0.0, 0.0, 90.0))
	for side: float in [-1.0, 1.0]:  # straw sticking out of the sleeves
		_cone(0.08, 0.16, color.lightened(0.1), Vector3(0.38 * side, 0.66, 0.0), Vector3(0.0, 0.0, 90.0 * side))
	_sphere(0.15, SACK, Vector3(0.0, 0.88, 0.0))
	for side: float in [-1.0, 1.0]:  # stitched eyes
		_box(Vector3(0.05, 0.016, 0.02), accent, Vector3(0.055 * side, 0.9, -0.142), Vector3(0.0, 0.0, 45.0))
		_box(Vector3(0.05, 0.016, 0.02), accent, Vector3(0.055 * side, 0.9, -0.142), Vector3(0.0, 0.0, -45.0))
	_cone(0.27, 0.17, color.darkened(0.25), Vector3(0.0, 1.04, 0.0))
	if armed:
		_cylinder(0.025, 0.66, WOOD.lightened(0.15), Vector3(0.36, 0.76, -0.2), Vector3(-50.0, 0.0, 0.0))


## Straw doesn't breathe: it only creaks a little.
func _idle(t: float) -> void:
	_sway.rotation.z = deg_to_rad(1.2) * sin(t * 1.1)
