class_name Plate
extends Area3D
## Pressure plate: pressed while any PushableBlock (light or heavy) rests on it, or a Hero when
## `stand` is set. `block_id` names the intended block for the solver; any block works here.

signal active_changed(on: bool)

const COLOR := Color("#8a8f99")
const MASK_BODIES := 1 | 2  # world (blocks) and hero

var marker_id := ""
var stand := false
var block_id := ""

var _active := false
var _top: MeshInstance3D = null


func setup(m: Dictionary, size: float) -> void:
	marker_id = str(m.get("id", ""))
	stand = bool(m.get("stand", false))
	block_id = str(m.get("block", ""))
	collision_layer = 0
	collision_mask = MASK_BODIES
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size * 0.8, 0.6, size * 0.8)
	cs.shape = box
	cs.position = Vector3(0, 0.35, 0)
	add_child(cs)
	_top = LevelBuilder.box_mesh(Vector3(size * 0.8, 0.1, size * 0.8), Vector3(0, 0.05, 0), COLOR)
	add_child(_top)


func is_active() -> bool:
	return _active


func _physics_process(_delta: float) -> void:
	var hero_on := false
	var weights: Array = []
	for b in get_overlapping_bodies():
		if b is PushableBlock:
			weights.append((b as PushableBlock).weight)
		elif b is Hero:
			hero_on = true
	var on := PuzzleLogic.plate_pressed(stand, hero_on, weights)
	if on == _active:
		return
	_active = on
	if _top != null:
		_top.position.y = 0.01 if on else 0.05
		_top.material_override = Toon.material(COLOR, true, COLOR.darkened(0.4)) if on else Toon.material(COLOR)
	active_changed.emit(on)
