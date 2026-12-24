class_name Clue
extends Area3D
## Something small to look at closely for a quest (marker `clue`: `target`, `look`, `text`).
## Counts once per run toward an `interact` goal on `target`.

const LAYER_INTERACT := 32

var marker_id := ""
var target := ""
var text := ""

var _seen := false


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	target = str(m.get("target", "clue"))
	text = str(m.get("text", ""))
	add_to_group("interactable")
	add_to_group("clue")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.9
	cs.shape = sph
	cs.position.y = 0.3
	add_child(cs)
	var pen := MeshPen.new()
	for i in 4:  # a line of strange prints
		var at := Vector3(0.22 * (1.0 if i % 2 else -1.0), 0.03, -0.75 + 0.5 * float(i))
		for k in 9:
			var a := deg_to_rad(-120.0 + 30.0 * float(k))
			pen.box(at + Vector3(sin(a) * 0.15, 0, -cos(a) * 0.17), Vector3(0.09, 0.05, 0.09), Color("#ffb060"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.5))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func prompt() -> String:
	return "Seen" if _seen else "Look closely"


func prompt_enabled() -> bool:
	return not _seen


func interact(_hero: Hero) -> void:
	if _seen or not is_inside_tree():
		return
	_seen = true
	Audio.sfx("page")
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.quest_interact(target)
		if text != "":
			lv._toast(text)
