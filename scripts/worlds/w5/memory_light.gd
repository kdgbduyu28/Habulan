class_name MemoryLight
extends Area3D
## A moment the village kept (marker `memory`: `dialogue`, `target`, `people` 1..3, `facing`). Pale
## figures stand as they stood that evening; looking at them plays the scene and counts one
## `interact` toward `target`.

const PALE := Color("#a8e4f0")

var marker_id := ""
var target := ""
var dialogue := ""

var _seen := false
var _people: Node3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	target = str(m.get("target", ""))
	dialogue = str(m.get("dialogue", ""))
	rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
	add_to_group("interactable")
	add_to_group("memory")
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.3
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	_people = Node3D.new()
	add_child(_people)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	var n := clampi(int(m.get("people", 2)), 1, 3)
	for i in n:
		var tall: float = [1.0, 0.72, 0.86][i]
		var at := Vector3((float(i) - float(n - 1) * 0.5) * 0.72, 0, -0.55 + 0.12 * float(i % 2))
		pen.tube([at + Vector3(0, 0.08, 0), at + Vector3(0, 0.55, 0) * tall, at + Vector3(0, 1.1, 0) * tall], 0.3 * tall, 0.13 * tall, 8, PALE)
		pen.blob(at + Vector3(0, 1.3, 0) * tall, Vector3.ONE * 0.17 * tall, PALE, Color.WHITE, rng, 0.0, 0.0, 8, 6)
		for s: float in [-1.0, 1.0]:
			pen.tube([at + Vector3(s * 0.13, 1.02, 0) * tall, at + Vector3(s * 0.27, 0.62, 0.05) * tall], 0.05, 0.04, 5, PALE)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flood._flat(Color.WHITE, 0.55))
	(mi.mesh as ArrayMesh).surface_get_material(0).set("vertex_color_use_as_albedo", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_people.add_child(mi)
	add_child(Landmarks._light(Vector3(0, 1.4, 0), PALE, 5.0, 1.1))


func _process(_delta: float) -> void:
	_people.position.y = 0.05 + 0.04 * sin(Time.get_ticks_msec() * 0.0015)


func prompt() -> String:
	return "Remember" if not _seen else "Remember again"


func prompt_enabled() -> bool:
	return true


func interact(_hero: Hero) -> void:
	if not is_inside_tree():
		return
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv == null:
		return
	Audio.sfx("whisper")
	if not _seen:
		_seen = true
		lv.quest_interact(target)
	if dialogue != "":
		lv.play_dialogue(dialogue)
