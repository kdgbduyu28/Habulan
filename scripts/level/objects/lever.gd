class_name Lever
extends Area3D
## A lever (marker `lever`, optional `weight: "heavy"`), in group "interactable". Pulling it
## latches it on for good: a puzzle source that holds its linked gate open. A heavy lever only
## moves for a hero whose puzzle block has `heavy_block` (Totoy braces it); the others read
## "Too heavy" and use the block-plus-plate alternative wired to the same gate (`mode: "any"`).

signal active_changed(on: bool)

const LAYER_INTERACT := 32
const COLOR := Color("#5b4636")
const KNOB := Color("#9aa0a6")

var marker_id := ""
var weight := "light"

var _active := false
var _handle: Node3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	weight = "heavy" if str(m.get("weight", "light")) == "heavy" else "light"
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.0
	cs.shape = sph
	cs.position = Vector3(0, 0.7, 0)
	add_child(cs)
	add_child(LevelBuilder.box_mesh(Vector3(0.6, 0.3, 0.4), Vector3(0, 0.15, 0), COLOR))
	_handle = Node3D.new()
	_handle.position = Vector3(0, 0.3, 0)
	_handle.rotation.x = deg_to_rad(-40.0)
	var thick := 0.14 if weight == "heavy" else 0.08
	_handle.add_child(LevelBuilder.box_mesh(Vector3(thick, 1.0, thick), Vector3(0, 0.5, 0), KNOB))
	_handle.add_child(LevelBuilder.box_mesh(Vector3(0.22, 0.22, 0.22), Vector3(0, 1.0, 0), COLOR.darkened(0.3)))
	add_child(_handle)


func is_active() -> bool:
	return _active


## Whether `hero` can move it: a heavy lever needs `heavy_block`.
func can_pull(hero: Hero) -> bool:
	if hero == null:
		return false
	return weight != "heavy" or hero.puzzle_can("heavy_block", "")


func prompt() -> String:
	var hero := Hero.current(get_tree()) if is_inside_tree() else null
	if hero != null and not can_pull(hero):
		return "Too heavy"
	return "Pull"


func prompt_enabled() -> bool:
	var hero := Hero.current(get_tree()) if is_inside_tree() else null
	return hero == null or can_pull(hero)


func interact(hero: Hero) -> void:
	if _active or not can_pull(hero):
		return
	_active = true
	remove_from_group("interactable")
	if is_inside_tree():
		create_tween().tween_property(_handle, "rotation:x", deg_to_rad(40.0), 0.35)
	else:
		_handle.rotation.x = deg_to_rad(40.0)
	active_changed.emit(true)
