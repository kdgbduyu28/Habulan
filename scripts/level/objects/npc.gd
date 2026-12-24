class_name Npc
extends Area3D
## A villager inside a level (marker `npc`): a Figure (its `look`, else a placeholder in its
## `color`) with a name label, in group
## "interactable" (prompt "Talk"). Interacting hands the talk to the Level (Level.talk_to):
## its dialogue plays, then the quests it `offers` are accepted, the ones it `claims` are paid,
## and a `tao_stall` NPC opens Tao's cart. Talking is refused ("Not now", greyed) while any
## enemy within BUSY_RADIUS is winding up or attacking; the dialogue pauses the tree, so
## nothing lands while it is open.

const LAYER_INTERACT := 32
const LAYER_WORLD := 1
const BUSY_RADIUS := 8.0
## Enemy states that refuse a talk (melee windup/attack, a bat's or the Aswang's dive and screech).
const BUSY_STATES: PackedStringArray = ["windup", "attack", "dive", "screech",
		"wind_sweep", "sweep", "wind_slam", "slam", "wind_gears", "pulse"]

var marker_id := ""
var npc_id := ""
var display_name := ""
var dialogue := ""
var offers: PackedStringArray = PackedStringArray()
var claims: PackedStringArray = PackedStringArray()
var tao_stall := false
var is_sign := false
## What a quest brings to this villager (`receives`) and that quest (`receives_quest`).
var receives := ""
var receives_quest := ""

var _figure: Figure = null
var _label: Label3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	npc_id = str(m.get("npc_id", marker_id))
	display_name = str(m.get("name", npc_id.capitalize()))
	dialogue = str(m.get("dialogue", ""))
	offers = _ids(m.get("offers", []))
	claims = _ids(m.get("claims", []))
	tao_stall = bool(m.get("tao_stall", false))
	receives = str(m.get("receives", ""))
	receives_quest = str(m.get("receives_quest", ""))
	rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
	add_to_group("interactable")
	add_to_group("npc")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position = Vector3(0, 0.6, 0)
	add_child(cs)
	# A solid body so the hero bumps into the villager instead of walking through.
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var bcs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.1
	bcs.shape = cap
	bcs.position = Vector3(0, 0.55, 0)
	body.add_child(bcs)
	add_child(body)
	_figure = Figure.new()
	_figure.name = "Figure"
	add_child(_figure)
	# A marker `look` (data/looks.json) dresses the villager in a KayKit model; without one,
	# or with an unknown one, the placeholder in the marker's `color` stands in.
	var color := Db.hex_color(str(m.get("color", "#8a7a5a")), Color("#8a7a5a"))
	var look := str(m.get("look", ""))
	is_sign = bool(m.get("sign", false))
	if is_sign:  # something to read, not someone
		var board := _figure.setup_empty(0.95)
		board.add_child(LevelBuilder.box_mesh(Vector3(0.1, 0.8, 0.1), Vector3(0, 0.4, 0), Color("#5a3d28")))
		board.add_child(LevelBuilder.box_mesh(Vector3(0.8, 0.5, 0.06), Vector3(0, 0.85, -0.06), Color("#8a6442")))
		for i in 3:
			board.add_child(LevelBuilder.box_mesh(Vector3(0.5 - 0.1 * float(i), 0.04, 0.02), Vector3(0, 0.98 - 0.12 * float(i), -0.1), Color("#2a1c14")))
	elif bool(m.get("duwende", false)):
		var folk := DuwendeLook.new()
		folk.name = "Look"
		_figure.setup_empty(0.95).add_child(folk)
		folk.dress(m)
	elif look != "" and not Db.look(look).is_empty():
		_figure.setup_model(look, 1.05, color)
	else:
		_figure.setup(color, 1.05)
	_label = Label3D.new()
	if UiKit.font() != null:
		_label.font = UiKit.font()
	_label.name = "Name"
	_label.text = display_name
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 40
	_label.outline_size = 8
	_label.pixel_size = 0.01
	_label.position = Vector3(0, 1.55, 0)
	add_child(_label)


static func _ids(v: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if v is Array:
		for x in (v as Array):
			out.append(str(x))
	return out


## True when no enemy within BUSY_RADIUS is in a wind-up or attack.
func can_talk() -> bool:
	if not is_inside_tree():
		return true
	return not enemy_threat(get_tree(), global_position)


## Any living enemy within BUSY_RADIUS of `at` is winding up or attacking.
static func enemy_threat(tree: SceneTree, at: Vector3) -> bool:
	if tree == null:
		return false
	for e in tree.get_nodes_in_group("enemies"):
		if not (e is Enemy) or not (e as Enemy).is_alive():
			continue
		if (BUSY_STATES.has((e as Enemy).state()) or WorldPacks.list("busy_states").has((e as Enemy).state())) and (e as Node3D).global_position.distance_to(at) <= BUSY_RADIUS:
			return true
	return false


func prompt() -> String:
	return "Talk" if can_talk() else "Not now"


## The HUD draws the prompt greyed when this is false.
func prompt_enabled() -> bool:
	return can_talk()


func interact(hero: Hero) -> void:
	if not can_talk():
		return
	if not is_sign and hero != null and is_instance_valid(hero) and is_inside_tree():
		var d := hero.global_position - global_position
		d.y = 0.0
		if d.length() > 0.05:
			rotation.y = atan2(-d.x, -d.z)  # turns to face the hero
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("talk_to"):
		level.call("talk_to", self)
