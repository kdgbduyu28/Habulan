class_name KingLook
extends DuwendeLook
## The Duwende King: a duwende grown broad, with a great hammer in both hands, a lantern at his
## belt and a pack of humming crystal strapped to his back.

const CRYSTAL := Color("#b98cff")

var hammer: Node3D = null
var pack: Array[MeshInstance3D] = []

var _pose := ""
var _pose_tween: Tween = null


func _build(def: Dictionary) -> void:
	pack.clear()
	super._build(def)
	# Broader, with a worn mantle, a gold band and a grey-streaked beard.
	_box(Vector3(0.66, 0.12, 0.42), Color("#7a2420"), Vector3(0, 0.62, 0.02), Vector3(-6, 0, 0))
	_cone(0.17, 0.34, Color("#d8cdb8"), Vector3(0, -0.28, -0.14), Vector3(168, 0, 0), head)
	for i in 5:
		var a := deg_to_rad(-60.0 + 30.0 * float(i))
		_cone(0.045, 0.16, Color("#e0a526"), Vector3(sin(a) * 0.25, 0.22, -cos(a) * 0.25), Vector3(-8, 0, 0), head)
	_box(Vector3(0.44, 0.4, 0.2), Color("#4a3322"), Vector3(0, 0.5, 0.26))
	for i in 7:
		var x := -0.2 + 0.2 * float(i % 3) + (0.1 if i >= 3 else 0.0)
		var c := _cone(0.1, 0.46 + 0.1 * float(i % 2), CRYSTAL, Vector3(x * 0.95, 0.72 + 0.06 * float(i / 3), 0.32),
				Vector3(24.0 + 12.0 * float(i / 3), 0, -28.0 * x / 0.2))
		c.material_override = Toon.material(CRYSTAL, false, CRYSTAL * 0.5)
		pack.append(c)
	hammer = _pivot("Hammer", Vector3(0.05, -0.32, -0.08), arm_r)
	_cylinder(0.035, 1.0, Color("#6b4a30"), Vector3(0, 0.3, 0), Vector3.ZERO, hammer)
	_box(Vector3(0.5, 0.28, 0.28), Color("#7c7c86"), Vector3(0, 0.82, 0), Vector3.ZERO, hammer)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.06, 0.34, 0.34), Color("#c79a4a"), Vector3(0.24 * s, 0.82, 0), Vector3.ZERO, hammer)
	_lantern(arm_l)
	pose("rest")


## Arm poses: [right arm degrees, hammer degrees, body lean degrees].
const POSES := {
	"rest": [Vector3(-20, 0, 10), Vector3(-15, 0, 0), 0.0],
	"side": [Vector3(-70, -80, 0), Vector3(-20, 0, 0), 0.0],
	"sweep": [Vector3(-80, 80, 0), Vector3(-10, 0, 0), 0.0],
	"over": [Vector3(-185, 0, 10), Vector3(210, 0, 0), 14.0],
	"down": [Vector3(-55, 0, 5), Vector3(-75, 0, 0), -24.0],
	"charge": [Vector3(-150, 0, 40), Vector3(130, 0, 0), 6.0],
}


func pose(p: String, time := 0.18) -> void:
	if p == _pose or not POSES.has(p) or arm_r == null:
		return
	_pose = p
	var want: Array = POSES[p]
	if _pose_tween != null:
		_pose_tween.kill()
	if not is_inside_tree():
		arm_r.rotation_degrees = want[0]
		hammer.rotation_degrees = want[1]
		_body.rotation_degrees.x = want[2]
		return
	_pose_tween = create_tween().set_parallel(true)
	_pose_tween.tween_property(arm_r, "rotation_degrees", want[0], time)
	_pose_tween.tween_property(hammer, "rotation_degrees", want[1], time)
	_pose_tween.tween_property(_body, "rotation_degrees:x", want[2], time)


func current_pose() -> String:
	return _pose
