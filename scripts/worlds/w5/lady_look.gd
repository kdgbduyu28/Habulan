class_name LadyLook
extends EnemyLook
## The White Lady: a long white gown with wide panuelo sleeves, dark hair to her waist and a sampaguita
## garland. Her face is calm. Poses: "drift", "raise" (both arms up), "reach" (one sleeve drawn
## back), "sweep", "low" (bent, hair fallen forward) and "rest".

const GOWN := Color("#f4f6ff")
const HAIR := Color("#2a2438")

var _arms: Array[Node3D] = []
var _head: Node3D = null
var _pose := "drift"


func _build(def: Dictionary) -> void:
	var glow := Color("#8fa8d8") * float(def.get("glow", 0.5))
	var white := Toon.material(GOWN, true, glow)
	var shade := Toon.material(color, true, glow * 0.7)
	for i in 3:
		var c := _cone(0.36 - 0.07 * i, 0.66, GOWN, Vector3(0, 0.36 + 0.16 * i, 0))
		(_own_mesh(c) as CylinderMesh).top_radius = 0.13
		(c.mesh as CylinderMesh).radial_segments = 14
		c.material_override = shade if i == 1 else white
	_capsule(0.13, 0.36, GOWN, Vector3(0, 0.84, 0)).material_override = white
	_head = _pivot("Head", Vector3(0, 1.0, 0))
	_sphere(0.115, Color("#f6e6dc"), Vector3(0, 0.08, -0.02), _head)
	_sphere(0.13, HAIR, Vector3(0, 0.11, 0.035), _head)
	_box(Vector3(0.24, 0.6, 0.07), HAIR, Vector3(0, -0.2, 0.12), Vector3(6, 0, 0), _head)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.05, 0.42, 0.05), HAIR, Vector3(s * 0.12, -0.12, -0.02), Vector3(0, 0, s * 4.0), _head)
		_box(Vector3(0.045, 0.012, 0.01), HAIR, Vector3(s * 0.045, 0.085, -0.13), Vector3(0, 0, s * 8.0), _head)  # closed eyes
		var arm := _pivot("Arm", Vector3(s * 0.16, 0.92, 0))
		_capsule(0.05, 0.3, GOWN, Vector3(s * 0.06, -0.12, -0.03), Vector3(10, 0, s * 20.0), arm).material_override = white
		var sleeve := _cone(0.17, 0.4, GOWN, Vector3(s * 0.12, -0.34, -0.06), Vector3(8, 0, s * 14.0), arm)
		(_own_mesh(sleeve) as CylinderMesh).top_radius = 0.05
		sleeve.material_override = shade
		_arms.append(arm)
	for i in 9:  # sampaguita
		var a := PI * float(i) / 8.0
		_sphere(0.022, Color("#fffbe0"), Vector3(cos(a) * 0.13, 0.9 - sin(a) * 0.16, -0.14))


func pose(p: String) -> void:
	_pose = p


func _idle(t: float) -> void:
	_sway.position.y = (0.02 if _pose == "low" else 0.12) + 0.04 * sin(t * 1.7)
	_sway.rotation.x = lerpf(_sway.rotation.x, 0.0 if _pose != "low" else -0.3, 0.1)
	_head.rotation.x = lerpf(_head.rotation.x, {"low": -0.6, "raise": 0.35, "rest": 0.15}.get(_pose, 0.0), 0.12)
	for i in _arms.size():
		var s := -1.0 if i == 0 else 1.0
		var want := Vector3(0.1 * sin(t * 1.7 + s), 0, 0)
		match _pose:
			"raise":
				want = Vector3(0.2, 0, s * 2.5)
			"reach":
				want = Vector3(1.5, -1.9, 0) if i == 1 else Vector3(0.4, 0, 0)
			"sweep":
				want = Vector3(1.5, 1.5, 0) if i == 1 else Vector3(0.2, 0, 0)
			"rest":
				want = Vector3(0.9, s * 0.6, 0)
		_arms[i].rotation = _arms[i].rotation.lerp(want, 0.35 if _pose == "sweep" else 0.14)


## No fall: she rises a little and thins into light.
func die(time: float) -> void:
	pose("rest")
	if _body == null or not is_inside_tree():
		return
	for m in find_children("*", "MeshInstance3D", true, false):
		create_tween().tween_property(m, "transparency", 1.0, time)
	create_tween().tween_property(_body, "position:y", 0.7, time)
