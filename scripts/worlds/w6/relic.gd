class_name Relic
extends Area3D
## Something left behind to pick up for a quest (marker `relic`: `target`, `look` banner | page,
## `text`). Counts once a run toward an `interact` goal on `target`.

const LAYER_INTERACT := 32

var marker_id := ""
var target := ""
var text := ""

var _taken := false
var _model: MeshInstance3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	target = str(m.get("target", "relic"))
	text = str(m.get("text", ""))
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.9
	cs.shape = sph
	cs.position.y = 0.4
	add_child(cs)
	var pen := MeshPen.new()
	if str(m.get("look", "banner")) == "page":
		for i in 3:
			pen.box(Vector3(0.06 * float(i), 0.06 + 0.04 * float(i), 0), Vector3(0.4, 0.02, 0.52), Color("#f0e4c4").darkened(0.08 * float(i)), Basis(Vector3.UP, 0.35 * float(i)))
	else:  # a village banner: bright, rolled at one end, its pole broken
		pen.tube([Vector3(-0.8, 0.12, 0), Vector3(0.75, 0.2, 0.1)], 0.05, 0.05, 5, Color("#8a6442"))
		for i in 4:
			var c := [Color("#c8372d"), Color("#e0a526"), Color("#f5efe0"), Color("#3a78b8")][i] as Color
			pen.box(Vector3(-0.5 + 0.3 * float(i), 0.1 + 0.03 * float(i % 2), 0.36), Vector3(0.3, 0.05, 0.7), c)
	_model = MeshInstance3D.new()
	_model.mesh = pen.commit(Flora.material(Color.WHITE, 0.3))
	add_child(_model)
	add_child(GlowRing.make(0.8, Color("#ffd27a", 0.8)))


func prompt() -> String:
	return "Pick it up"


func prompt_enabled() -> bool:
	return not _taken


func interact(_hero: Hero) -> void:
	if _taken or not is_inside_tree():
		return
	_taken = true
	visible = false
	remove_from_group("interactable")
	set_deferred("collision_layer", 0)
	Audio.sfx("page")
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.quest_interact(target)
		if text != "":
			lv._toast(text)
