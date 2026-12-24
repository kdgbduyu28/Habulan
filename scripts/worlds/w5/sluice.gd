class_name Sluice
extends Area3D
## A wheel on a stone frame that opens a drain under the floods linked to it (marker `sluice`).
## Turned once it stays open.

const TURN_TIME := 1.4

var marker_id := ""

var _on := false
var _wheel: Node3D = null
var _lamp: MeshInstance3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
	add_to_group("interactable")
	add_to_group("sluice")
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	var stone := Color("#6e7f8c")
	var pen := MeshPen.new()
	pen.box(Vector3(0, 0.1, -0.35), Vector3(1.7, 0.2, 0.9), stone.darkened(0.15))
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.68, 0.85, -0.45), Vector3(0.26, 1.5, 0.34), stone)
	pen.box(Vector3(0, 1.66, -0.45), Vector3(1.85, 0.26, 0.42), stone.lightened(0.08))
	pen.box(Vector3(0, 0.75, -0.56), Vector3(1.1, 1.1, 0.1), Color("#4a3a30"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	add_child(mi)
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 0.95, -0.24)
	add_child(_wheel)
	var wp := MeshPen.new()
	var iron := Color("#c9803f")
	for i in 12:
		var a := TAU * float(i) / 12.0
		wp.box(Vector3(cos(a), sin(a), 0) * 0.5, Vector3(0.28, 0.11, 0.12), iron, Basis(Vector3.BACK, a + PI * 0.5))
	for i in 3:
		wp.box(Vector3.ZERO, Vector3(1.0, 0.09, 0.09), iron.lightened(0.12), Basis(Vector3.BACK, PI * float(i) / 3.0))
	wp.box(Vector3(0, 0, 0.05), Vector3(0.2, 0.2, 0.16), Color("#f0c070"))
	var wm := MeshInstance3D.new()
	wm.mesh = wp.commit(Flora.material(Color.WHITE, 0.25))
	_wheel.add_child(wm)
	_lamp = LevelBuilder.box_mesh(Vector3(0.18, 0.18, 0.18), Vector3(0, 1.9, -0.45), Color.WHITE)
	add_child(_lamp)
	_light()


func _light() -> void:
	var c := Color("#7dffd8") if _on else Color("#ffb060")
	_lamp.material_override = Toon.material(c, false, c)


func is_active() -> bool:
	return _on


func prompt() -> String:
	return "Drain open" if _on else "Turn the sluice wheel"


func prompt_enabled() -> bool:
	return not _on


func interact(_hero: Hero) -> void:
	if _on:
		return
	_on = true
	_light()
	Audio.sfx_at("ratchet", global_position, 0.9, 3.0)
	Audio.sfx_at("drain", global_position, 1.0, 4.0)
	if is_inside_tree():
		create_tween().tween_property(_wheel, "rotation:z", TAU, TURN_TIME).set_trans(Tween.TRANS_CUBIC)
