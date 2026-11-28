class_name Chest
extends Area3D
## A chest (marker `chest`): interact to open. The lid swings open (LID_TIME), then the
## `contents` ({gold?, wood?, metal_scraps?, spirit_dust?, heart_piece?: bool}) spill out as
## Pickups around it. With `hidden` it is in group "hidden": invisible and closed to interact
## until revealed (Teks's reveal, later the Spirit Lantern), like a hidden extra.

signal opened

const LAYER_INTERACT := 32
const COLOR := Color("#7a4f2a")
const TRIM := Color("#e0a526")
const LID_TIME := 0.35
const SPILL_RADIUS := 0.9
const SPILL_ARM := 0.3
const MODEL := "dungeon/chest.glb"
const MODEL_SCALE := 0.5
## The KayKit lid node's hinge (model units).
const LID_HINGE := Vector3(0.0, 0.5, -0.56)

var marker_id := ""
var contents: Dictionary = {}
var hidden := false
var secret := false
## A quest item inside (`item`, e.g. the 1-4 keepsake): recorded when the chest opens.
var item := ""

var _open := false
var _shown := true
var _reveal_t := 0.0
var _lid_pivot: Node3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	var c: Variant = m.get("contents", {})
	contents = c if c is Dictionary else {}
	# A lantern chest is always hidden (only the Spirit Lantern or a reveal shows it).
	hidden = bool(m.get("hidden", false)) or bool(m.get("lantern", false))
	secret = bool(m.get("secret", false))
	item = str(m.get("item", ""))
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.8, 0.7)
	cs.shape = box
	cs.position = Vector3(0, 0.4, 0)
	add_child(cs)
	_lid_pivot = Node3D.new()
	_lid_pivot.name = "Lid"
	var body_mesh := Kit.model_mesh(MODEL, "chest")
	var lid_mesh := Kit.model_mesh(MODEL, "chest_lid")
	if body_mesh != null and lid_mesh != null:
		# KayKit dungeon chest at MODEL_SCALE: the lid is its own mesh, hinged at the back.
		var body := MeshInstance3D.new()
		body.name = "Model"
		body.mesh = body_mesh
		body.scale = Vector3.ONE * MODEL_SCALE
		add_child(body)
		_lid_pivot.position = LID_HINGE * MODEL_SCALE
		add_child(_lid_pivot)
		var lid := MeshInstance3D.new()
		lid.mesh = lid_mesh
		lid.scale = Vector3.ONE * MODEL_SCALE
		_lid_pivot.add_child(lid)
	else:
		add_child(LevelBuilder.box_mesh(Vector3(0.8, 0.45, 0.5), Vector3(0, 0.225, 0), COLOR))
		_lid_pivot.position = Vector3(0, 0.45, -0.25)  # hinged at the back edge
		add_child(_lid_pivot)
		_lid_pivot.add_child(LevelBuilder.box_mesh(Vector3(0.84, 0.14, 0.54), Vector3(0, 0.07, 0.25), COLOR.darkened(0.15)))
		_lid_pivot.add_child(LevelBuilder.box_mesh(Vector3(0.12, 0.16, 0.06), Vector3(0, 0.0, 0.52), TRIM))
	if hidden:
		add_to_group("hidden")
		_set_shown(false)


func is_open() -> bool:
	return _open


func prompt() -> String:
	return "Open"


func reveal(seconds: float) -> void:
	if not hidden or _open:
		return
	_reveal_t = maxf(_reveal_t, seconds)
	_set_shown(true)


func interact(_hero: Hero) -> void:
	open()


## Opens it once: the lid swings, then the contents spill.
func open() -> void:
	if _open or not _shown:
		return
	_open = true
	hidden = false
	_reveal_t = 0.0
	remove_from_group("interactable")
	remove_from_group("hidden")
	set_deferred("monitorable", false)
	Audio.sfx("chest")
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("chest_opened"):
		level.call("chest_opened", self)
	opened.emit()
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_lid_pivot, "rotation_degrees:x", -105.0, LID_TIME)
		tw.tween_callback(spill)
	else:
		_lid_pivot.rotation_degrees.x = -105.0
		spill()


## A chest opened on an earlier run: lid up, empty, not interactable, no spill.
func set_emptied() -> void:
	_open = true
	hidden = false
	_reveal_t = 0.0
	contents = {}
	remove_from_group("interactable")
	remove_from_group("hidden")
	_set_shown(true)
	monitorable = false
	_lid_pivot.rotation_degrees.x = -105.0


## The contents as Pickups on a ring around the chest, in its parent (the level's Objects).
func spill() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var finds: Array = []
	for k in contents:
		var v: Variant = contents[k]
		if v is bool:
			if v:
				finds.append([str(k), 1])
		elif int(v) > 0:
			finds.append([str(k), int(v)])
	var n := maxi(1, finds.size())
	for i in finds.size():
		var p := Pickup.new()
		p.setup(str(finds[i][0]), int(finds[i][1]))
		p.arm_time = SPILL_ARM
		p.name = "%s_%s" % [marker_id, str(finds[i][0])]
		var a := TAU * float(i) / float(n) + 0.4
		parent.add_child(p, true)
		p.global_position = global_position + Vector3(cos(a), 0.0, sin(a)) * SPILL_RADIUS


func _physics_process(delta: float) -> void:
	if not hidden or _reveal_t <= 0.0:
		return
	_reveal_t -= delta
	if _reveal_t <= 0.0:
		_reveal_t = 0.0
		_set_shown(false)


func _set_shown(on: bool) -> void:
	_shown = on or not hidden
	visible = _shown
	set_deferred("monitorable", _shown and not _open)
