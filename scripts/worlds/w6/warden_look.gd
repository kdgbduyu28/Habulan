class_name WardenLook
extends EnemyLook
## Seal warden: a tall robed keeper with a ring of six keys for a halo and a key as long as itself
## for a hammer. Each key is one of the seals' colours.

const GOLD := Color("#c9a24a")

var _halo: Node3D = null
var _arm: Node3D = null
var _state := "idle"


func _build(_def: Dictionary) -> void:
	_cone(0.36, 0.8, color, Vector3(0, 0.4, 0))
	_capsule(0.2, 0.5, color.lightened(0.06), Vector3(0, 0.68, 0))
	_box(Vector3(0.12, 0.72, 0.04), GOLD, Vector3(0, 0.48, -0.25), Vector3(-14, 0, 0))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.24, 0.1, 0.28), GOLD.darkened(0.2), Vector3(0.24 * s, 0.86, 0), Vector3(0, 0, -16.0 * s))
	_sphere(0.15, Color("#d9cfe0"), Vector3(0, 1.0, -0.02), null, 0.34)
	_box(Vector3(0.2, 0.03, 0.03), Color("#1a1020"), Vector3(0, 1.02, -0.15))
	for s: float in [-1.0, 1.0]:
		_eye(0.022, Color("#ff5a4a"), Vector3(0.05 * s, 1.02, -0.165))
	_halo = _pivot("Halo", Vector3(0, 1.04, 0.16))
	var tm := TorusMesh.new()
	tm.inner_radius = 0.33
	tm.outer_radius = 0.37
	tm.rings = 24
	tm.ring_segments = 5
	_part(tm, GOLD, Vector3.ZERO, Vector3(90, 0, 0), _halo)
	var tints: Array = DarkSeal.TINT.values()
	for i in 6:
		var a := TAU * float(i) / 6.0
		var c := Color(str(tints[i]))
		var k := _box(Vector3(0.05, 0.2, 0.04), c, Vector3(cos(a), sin(a), 0) * 0.43, Vector3(0, 0, rad_to_deg(a) - 90.0), _halo)
		k.material_override = Toon.material(c, false, c * 0.8)
	_arm = _pivot("Arm", Vector3(0.28, 0.82, 0))
	_capsule(0.07, 0.42, color, Vector3(0.02, -0.1, -0.14), Vector3(55, 0, 0), _arm)
	var key := _pivot("Key", Vector3(0.04, -0.2, -0.3), _arm)
	_cylinder(0.035, 1.2, GOLD, Vector3(0, 0.1, 0), Vector3.ZERO, key)
	_part(tm, GOLD, Vector3(0, -0.6, 0), Vector3(90, 0, 0), key).scale = Vector3.ONE * 0.5
	_box(Vector3(0.05, 0.1, 0.3), GOLD.lightened(0.1), Vector3(0, 0.66, -0.12), Vector3.ZERO, key)
	_box(Vector3(0.05, 0.1, 0.2), GOLD.lightened(0.1), Vector3(0, 0.48, -0.09), Vector3.ZERO, key)


func pose(s: String) -> void:
	_state = s


func _idle(t: float) -> void:
	_sway.position.y = 0.03 * sin(t * 2.0) + (0.0 if _state != "stagger" else -0.12)
	_halo.rotation.z = t * (3.0 if _state == "windup" else 0.5)
	var want := 0.0
	match _state:
		"windup":
			want = 105.0
		"attack":
			want = -62.0
		"recover", "stagger":
			want = -50.0
	_arm.rotation_degrees.x = lerpf(_arm.rotation_degrees.x, want, 0.4 if _state == "attack" else 0.14)
	_sway.rotation_degrees.x = lerpf(_sway.rotation_degrees.x, -20.0 if _state == "stagger" else 0.0, 0.15)
