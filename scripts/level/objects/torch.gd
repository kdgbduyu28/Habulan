class_name Torch
extends Area3D
## A torch on the ground, in group "interactable". interact() picks it up into the hero's hand
## (hero.carrying) and interacting again drops it at the hero's feet; Hero also drops it on a
## dodge, on damage and when a ladder or ledge climb starts. A lit torch lights braziers.

const COLOR := Color("#a0522d")
const FLAME := Color("#ff9a3c")
const HAND := Vector3(0.42, 0.45, -0.3)
const LAYER_INTERACT := 32

var marker_id := ""
var lit := false
var carrier: Hero = null

var _flame: MeshInstance3D = null
var _light: OmniLight3D = null
var _home_parent: Node = null
var _home_xform := Transform3D.IDENTITY
var _home_lit := false
var _home_set := false


static func flame_mesh(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.4
	mi.mesh = sm
	mi.material_override = Toon.material(FLAME, false, FLAME)
	return mi


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.45
	cs.shape = sph
	cs.position = Vector3(0, 0.45, 0)
	add_child(cs)
	add_child(LevelBuilder.box_mesh(Vector3(0.08, 0.7, 0.08), Vector3(0, 0.35, 0), COLOR))
	_flame = flame_mesh(0.12)
	_flame.position = Vector3(0, 0.78, 0)
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = FLAME
	_light.omni_range = 3.0
	_light.position = Vector3(0, 0.9, 0)
	add_child(_light)
	_flame.visible = false
	_light.visible = false
	if bool(m.get("lit", false)):
		light()
	_home_lit = lit


func light() -> void:
	lit = true
	add_to_group("light_source")  # lights hidden wisps (also while carried)
	if _flame != null:
		_flame.visible = true
	if _light != null:
		_light.visible = true


func prompt() -> String:
	return "Drop torch" if carrier != null else "Pick up torch"


func interact(hero: Hero) -> void:
	if hero == null:
		return
	if carrier == hero:
		drop()
	elif carrier == null and hero.carrying == null:
		pick_up(hero)


func pick_up(hero: Hero) -> void:
	_home_parent = get_parent()
	if not _home_set and is_inside_tree():
		_home_set = true
		_home_xform = global_transform
	carrier = hero
	hero.carrying = self
	hero._release_kit_holds()
	_move_to.call_deferred(hero, HAND, true)


## Puts the torch down at the carrier's feet, a little in front.
func drop() -> void:
	var h := carrier
	carrier = null
	if h == null or not is_instance_valid(h):
		return
	if h.carrying == self:
		h.carrying = null
	var at := h.global_position + h._facing_dir() * 0.6
	var parent: Node = _home_parent if _home_parent != null and is_instance_valid(_home_parent) else h.get_parent()
	_move_to.call_deferred(parent, at, false)


## Reparenting is deferred so a drop from inside a physics callback (a hit) is safe.
func _move_to(parent: Node, at: Vector3, local: bool) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if get_parent() != parent:
		reparent(parent, false)
	rotation = Vector3.ZERO
	if local:
		position = at
	else:
		global_position = at


## Back to where the level placed it and its starting lit state (death respawn). The hero
## drops it first.
func reset() -> void:
	if carrier != null and is_instance_valid(carrier) and carrier.carrying == self:
		carrier.carrying = null  # dropped here, not via drop(): its deferred move would undo the reset
	carrier = null
	if _home_set:
		var parent: Node = _home_parent if _home_parent != null and is_instance_valid(_home_parent) else get_parent()
		if parent != null and get_parent() != parent:
			reparent(parent, false)
		global_transform = _home_xform
	if lit and not _home_lit:
		lit = false
		remove_from_group("light_source")
		if _flame != null:
			_flame.visible = false
		if _light != null:
			_light.visible = false
	elif _home_lit and not lit:
		light()
