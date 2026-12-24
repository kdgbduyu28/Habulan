class_name MemoryLight
extends Area3D
## A moment the village kept (marker `memory`: `dialogue`, `target`, `people` 0..3, `facing`). Pale
## figures stand as they stood that evening (none: a framed portrait or a standing stone, `look`); looking at them plays the scene and counts one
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
	var n := clampi(int(m.get("people", 2)), 0, 3)
	if n == 0:
		_thing(str(m.get("look", "portrait")))
	for i in n:
		var tall: float = [1.0, 0.72, 0.86][i]
		var at := Vector3((float(i) - float(n - 1) * 0.5) * 0.72, 0, -0.55 + 0.12 * float(i % 2))
		pen.tube([at + Vector3(0, 0.08, 0), at + Vector3(0, 0.55, 0) * tall, at + Vector3(0, 1.1, 0) * tall], 0.3 * tall, 0.13 * tall, 8, PALE)
		pen.blob(at + Vector3(0, 1.3, 0) * tall, Vector3.ONE * 0.17 * tall, PALE, Color.WHITE, rng, 0.0, 0.0, 8, 6)
		for s: float in [-1.0, 1.0]:
			pen.tube([at + Vector3(s * 0.13, 1.02, 0) * tall, at + Vector3(s * 0.27, 0.62, 0.05) * tall], 0.05, 0.04, 5, PALE)
	var mist := Flood._flat(Color.WHITE, 0.55)
	mist.vertex_color_use_as_albedo = true
	Flood._mesh(_people, pen, mist)
	add_child(Landmarks._light(Vector3(0, 1.4, 0), PALE, 5.0, 1.1))


## Something left behind to read, instead of people.
func _thing(look: String) -> void:
	var pen := MeshPen.new()
	if look == "stone":
		pen.box(Vector3(0, 0.12, -0.6), Vector3(1.5, 0.24, 0.8), VillageLook.STONE_DARK)
		pen.box(Vector3(0, 0.95, -0.65), Vector3(1.05, 1.6, 0.26), VillageLook.STONE)
		for i in 4:
			pen.box(Vector3(0, 1.4 - 0.22 * float(i), -0.51), Vector3([0.5, 0.76, 0.7, 0.4][i], 0.06, 0.02), PALE)
	elif look == "book":
		pen.box(Vector3(0, 0.45, -0.5), Vector3(1.1, 0.9, 0.7), VillageLook.WOOD)
		for s: float in [-1.0, 1.0]:
			pen.box(Vector3(s * 0.24, 0.96, -0.5), Vector3(0.46, 0.05, 0.56), Color("#f0e6cc"), Basis(Vector3.BACK, s * 0.16))
	else:
		pen.box(Vector3(0, 0.5, -0.65), Vector3(1.4, 1.0, 0.5), VillageLook.WOOD)
		pen.box(Vector3(0, 1.62, -0.68), Vector3(1.2, 1.1, 0.1), Color("#d9a94e"))
		pen.box(Vector3(0, 1.62, -0.63), Vector3(1.0, 0.9, 0.06), Color("#5a4a44"))
		for i in 4:
			pen.box(Vector3(-0.33 + 0.22 * float(i), 1.5 - 0.06 * float(i % 2), -0.59), Vector3(0.16, 0.42, 0.03), [Color("#8fa8c8"), Color("#e8d8c0"), Color("#c88a8a"), Color("#f4f0e8")][i])
			pen.box(Vector3(-0.33 + 0.22 * float(i), 1.78 - 0.06 * float(i % 2), -0.59), Vector3(0.12, 0.13, 0.03), Color("#d8a880"))
	Flood._mesh(self, pen, Flora.material(Color.WHITE, 0.25))


func _process(_delta: float) -> void:
	_people.position.y = 0.05 + 0.04 * sin(Time.get_ticks_msec() * 0.0015)


func prompt() -> String:
	return ("Look closely" if _people.get_child_count() == 0 else "Remember") if not _seen else "Look again"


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
