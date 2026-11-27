class_name QuestItem
extends Node3D
## A quest item lying in a level (marker `quest_item`: `item`, `quest`, optional `name`):
## a small glowing keepsake, collected on touch. Level.collect_quest_item records it in the
## run's result (quest_items, opened) and advances its quest at once. One-time through
## save.opened.

const COLOR := Color("#f2d07a")
const COLLECT_RADIUS := 0.8
const LIFT := 0.6
const SPIN := 2.0

var marker_id := ""
var item := ""
var quest := ""
var display_name := ""

var _taken := false
var _mesh: MeshInstance3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	item = str(m.get("item", marker_id))
	quest = str(m.get("quest", ""))
	display_name = str(m.get("name", item.replace("_", " ").capitalize()))
	add_to_group("quest_item")
	_mesh = LevelBuilder.box_mesh(Vector3(0.28, 0.28, 0.12), Vector3(0, LIFT, 0), COLOR)
	_mesh.material_override = Toon.material(COLOR, true, COLOR.darkened(0.3))
	add_child(_mesh)
	var light := OmniLight3D.new()
	light.light_color = COLOR
	light.omni_range = 2.0
	light.light_energy = 0.6
	light.position = Vector3(0, LIFT, 0)
	add_child(light)


func is_taken() -> bool:
	return _taken


func _physics_process(delta: float) -> void:
	if _taken:
		return
	if _mesh != null:
		_mesh.rotation.y += SPIN * delta
	var hero := Hero.current(get_tree()) if is_inside_tree() else null
	if hero == null or hero.state == Hero.State.DEAD:
		return
	if (hero.global_position + Vector3.UP * LIFT).distance_to(global_position + Vector3.UP * LIFT) <= COLLECT_RADIUS:
		collect()


## Records it on the running Level and removes it. Safe to call twice.
func collect() -> void:
	if _taken:
		return
	_taken = true
	visible = false
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("collect_quest_item"):
		level.call("collect_quest_item", self)
	queue_free()
