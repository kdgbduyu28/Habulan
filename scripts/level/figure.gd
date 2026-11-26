class_name Figure
extends Node3D
## Placeholder chibi built from capsules and spheres. Origin at the feet, nose toward -Z.
## Plan 5 swaps it for real models.

const BASE_HEIGHT := 1.1
const HEAD_RADIUS := 0.28

var _body: Node3D
var _scale := 1.0
var _crouched := false


func setup(color: Color, height := 1.1) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_scale = height / BASE_HEIGHT
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_crouched = false
	_body.scale = Vector3.ONE * _scale

	var torso := CapsuleMesh.new()
	torso.radius = 0.26
	torso.height = 0.7
	_add(torso, color, Vector3(0, 0.35, 0))

	var head := SphereMesh.new()
	head.radius = HEAD_RADIUS
	head.height = HEAD_RADIUS * 2.0
	var head_y := 0.7 + HEAD_RADIUS - 0.08
	_add(head, color.lightened(0.15), Vector3(0, head_y, 0))

	var nose := BoxMesh.new()
	nose.size = Vector3(0.1, 0.1, 0.1)
	_add(nose, color.lightened(0.5), Vector3(0, head_y - 0.02, -HEAD_RADIUS))


func body() -> Node3D:
	return _body


func set_crouch(on: bool) -> void:
	if _body == null or on == _crouched:
		return
	_crouched = on
	_body.scale = Vector3(_scale, _scale * (0.6 if on else 1.0), _scale)


func _add(mesh: Mesh, color: Color, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(color)
	mi.position = at
	_body.add_child(mi)
