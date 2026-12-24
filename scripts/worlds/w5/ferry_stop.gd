class_name FerryStop
extends Area3D
## One landing of a Ferry: a lantern post with a bell rope.

var ferry: Ferry = null
var far := false


func setup(p_ferry: Ferry, p_far: bool) -> void:
	ferry = p_ferry
	far = p_far
	add_to_group("interactable")
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.2
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	var pen := MeshPen.new()
	pen.box(Vector3(0.8, 0.9, 0.8), Vector3(0.14, 1.8, 0.14), Color("#5a4636"))
	pen.box(Vector3(0.6, 1.75, 0.8), Vector3(0.55, 0.08, 0.08), Color("#5a4636"))
	pen.box(Vector3(0.38, 1.5, 0.8), Vector3(0.24, 0.32, 0.24), Color("#ffce6a"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.4))
	add_child(mi)


func prompt() -> String:
	return ferry.prompt_at(far)


func prompt_enabled() -> bool:
	return ferry.ready_to_sail() and not ferry._moving


func interact(hero: Hero) -> void:
	ferry.use(hero, far)
