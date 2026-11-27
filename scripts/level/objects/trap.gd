class_name Trap
extends Area3D
## An old hunter's snare (marker `trap`: `quest`, optional `target`, default "trap"), in group
## "interactable". Interacting disarms it over DISARM_TIME (the jaws tween shut); then
## Level.trap_disarmed records it (result.interacts[target], opened) and advances its quest.
## One-time through save.opened: a replay builds it already disarmed.

const LAYER_INTERACT := 32
const DISARM_TIME := 0.8
const COLOR := Color("#6e6a60")

var marker_id := ""
var quest := ""
var target := "trap"

var _disarmed := false
var _busy := false
var _jaws: Array[Node3D] = []


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	quest = str(m.get("quest", ""))
	target = str(m.get("target", "trap"))
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.6, 1.0)
	cs.shape = box
	cs.position = Vector3(0, 0.3, 0)
	add_child(cs)
	add_child(LevelBuilder.box_mesh(Vector3(0.7, 0.04, 0.7), Vector3(0, 0.02, 0), COLOR.darkened(0.3)))
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0.04, 0.3 * side)
		pivot.rotation.x = deg_to_rad(-70.0 * side)  # open jaws lean outward
		pivot.add_child(LevelBuilder.box_mesh(Vector3(0.6, 0.3, 0.04), Vector3(0, 0.15, 0), COLOR))
		add_child(pivot)
		_jaws.append(pivot)


func is_disarmed() -> bool:
	return _disarmed


func is_busy() -> bool:
	return _busy


func prompt() -> String:
	return "Disarming..." if _busy else "Disarm"


func interact(_hero: Hero) -> void:
	if _disarmed or _busy:
		return
	_busy = true
	if is_inside_tree():
		var tw := create_tween().set_parallel(true)
		for j in _jaws:
			tw.tween_property(j, "rotation:x", 0.0, DISARM_TIME)
		tw.chain().tween_callback(_finish)
	else:
		_finish()


func _finish() -> void:
	_busy = false
	if _disarmed:
		return
	set_disarmed()
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("trap_disarmed"):
		level.call("trap_disarmed", self)


## Shut and harmless: not interactable any more (also how a replay builds it).
func set_disarmed() -> void:
	_disarmed = true
	_busy = false
	for j in _jaws:
		j.rotation.x = 0.0
	remove_from_group("interactable")
	set_deferred("monitorable", false)
