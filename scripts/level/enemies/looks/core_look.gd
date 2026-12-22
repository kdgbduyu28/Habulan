class_name CoreLook
extends NestLook
## The Workshop Core: brass plates and turning cogs round a furnace heart. It keeps NestLook's
## contract (heart() and eyes()), so SpiritNest drives it the same way.

var _cogs: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	_eyes.clear()
	_cogs.clear()
	var brass := Color("#c79a4a")
	_cylinder(0.72, 0.24, Color("#4a4450"), Vector3(0, 0.12, 0))
	_cylinder(0.5, 0.2, brass, Vector3(0, 0.32, 0))
	for i in 6:
		var a := TAU * float(i) / 6.0
		_box(Vector3(0.12, 0.95, 0.1), Color("#6d6d76"), Vector3(sin(a) * 0.52, 0.7, cos(a) * 0.52), Vector3(0, rad_to_deg(a), 0))
	_cylinder(0.6, 0.14, brass, Vector3(0, 1.2, 0))
	_cylinder(0.16, 0.36, Color("#4a4450"), Vector3(0.2, 1.42, 0.1))
	_heart = _sphere(0.36, color.lightened(0.2), Vector3(0, 0.76, 0))
	_heart.name = "Heart"
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.5
		var cog := _pivot("Cog%d" % i, Vector3(sin(a) * 0.66, 0.5 + 0.2 * float(i), cos(a) * 0.66))
		cog.rotation = Vector3(PI * 0.5, a, 0)
		var pen := MeshPen.new()
		BurrowLook.gear(pen, Vector3.ZERO, 0.28, 0.1, 9, brass)
		var mi := MeshInstance3D.new()
		mi.mesh = pen.commit(null)
		mi.material_override = Toon.material(brass)
		cog.add_child(mi)
		_cogs.append(mi)
	for i in 3:
		var b := deg_to_rad(-30.0 + 30.0 * float(i))
		var eye := _eye(0.07, EYE, Vector3(sin(b) * 0.6, 1.2, -cos(b) * 0.6))
		eye.material_override = Toon.material(EYE, false, EYE * 0.4)
		_eyes.append(eye)


func _idle(t: float) -> void:
	super._idle(t)
	_sway.rotation.y = 0.0
	for i in _cogs.size():
		_cogs[i].rotation.y = t * (1.5 if i % 2 else -1.5)
