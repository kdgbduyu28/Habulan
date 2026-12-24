class_name BellAnchor
extends Node3D
## One of the three bells that ward the White Lady in her later phases: a thread of light runs from
## it to her until it is struck. Any blow, shot or spell rings it.

var lady: Node3D = null

var _rung := false
var _thread: MeshInstance3D = null
var _bell: MeshInstance3D = null


func _ready() -> void:
	add_to_group("bell_anchor")
	add_child(LevelBuilder.make_hurtbox(self, Vector3(1.1, 2.0, 1.1), Vector3(0, 1.0, 0)))
	add_to_group("lockable")
	var pen := MeshPen.new()
	pen.box(Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 1.0), Color("#74858f"))
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.45, 0.95, 0), Vector3(0.12, 1.7, 0.12), Color("#5a4636"))
	pen.box(Vector3(0, 1.8, 0), Vector3(1.2, 0.14, 0.18), Color("#6a5444"))
	Flood._mesh(self, pen, Flora.material(Color.WHITE))
	var bp := MeshPen.new()
	bp.tube([Vector3(0, 1.7, 0), Vector3(0, 1.6, 0), Vector3(0, 1.2, 0), Vector3(0, 1.08, 0)], 0.16, 0.42, 12, Color.WHITE)
	_bell = MeshInstance3D.new()
	_bell.mesh = bp.commit(Flora.material(Color.WHITE))
	_bell.material_override = Toon.material(Color("#ffc36b"), false, Color("#c98a3a"))
	add_child(_bell)
	_thread = LevelBuilder.box_mesh(Vector3(0.06, 0.06, 1.0), Vector3.ZERO, Color.WHITE)
	_thread.material_override = Flood._flat(Color("#d8c0ff"), 0.75)
	_thread.top_level = true
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_thread)


func is_rung() -> bool:
	return _rung


func is_alive() -> bool:
	return not _rung


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.3


func take_hit(info: HitInfo) -> void:
	if info == null or info.team != "hero" or _rung:
		return
	_rung = true
	remove_from_group("lockable")
	_thread.visible = false
	_bell.material_override = Toon.material(Color("#8ff2ff"), false, Color("#5ac8e0"))
	Audio.sfx_at("echo_bell", global_position, 1.1, 5.0)
	if lady != null and is_instance_valid(lady) and lady.has_method("bell_rung"):
		lady.call("bell_rung")


func _physics_process(_delta: float) -> void:
	if _rung or lady == null or not is_instance_valid(lady):
		_thread.visible = false
		return
	var a := lock_point()
	var d := lady.global_position + Vector3.UP * 1.2 - a
	if d.length() > 0.3:
		_thread.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT).scaled_local(Vector3(1, 1, d.length())), a + d * 0.5)
