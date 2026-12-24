class_name SpiritGuide
extends Area3D
## A spirit guide shut in a cage (marker `guide`: `guide_id`, `name`, `text`). Whatever is linked to
## it holds the cage shut; once all of that is broken, opening it lets the spirit go and counts
## toward `spirit_guide` for the quests.

const LAYER_INTERACT := 32
const TARGET := "spirit_guide"
const TINT := Color("#bff4ff")

var marker_id := ""
var guide_name := "The spirit"
var text := ""
var sources: Array = []
var freed := false

var _light: MeshInstance3D = null
var _t := 0.0


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	guide_name = str(m.get("name", "The spirit"))
	text = str(m.get("text", ""))
	add_to_group("interactable")
	add_to_group("spirit_guide")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.2
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	var cage := MeshInstance3D.new()
	cage.mesh = Landmarks.mesh("spirit_cage", Color.WHITE)
	add_child(cage)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	pen.blob(Vector3.ZERO, Vector3(0.26, 0.36, 0.26), TINT, Color.WHITE, rng, 0.06, 0.6, 9, 6)
	pen.tube([Vector3(0, -0.25, 0), Vector3(0.05, -0.6, 0.12)], 0.14, 0.0, 6, TINT, 0.8, 0.4)
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(0.09 * s, 0.06, -0.25), Vector3(0.06, 0.09, 0.04), Color("#1d2c52"))
	_light = MeshInstance3D.new()
	_light.mesh = pen.commit(Flora.material(Color.WHITE, 0.9))
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.position.y = 1.25
	add_child(_light)
	add_child(Landmarks._light(Vector3(0, 1.4, 0), TINT, 6.0, 1.0))


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)


func is_open() -> bool:
	for s in sources:
		if is_instance_valid(s) and not bool(s.call("is_active")):
			return false
	return true


func prompt() -> String:
	return "Free the spirit" if is_open() else "Held shut by something near"


func prompt_enabled() -> bool:
	return not freed and is_open()


func interact(_hero: Hero) -> void:
	if freed or not is_open() or not is_inside_tree():
		return
	freed = true
	remove_from_group("interactable")
	set_deferred("collision_layer", 0)
	Audio.sfx_at("chime", global_position, 1.1, 3.0)
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.quest_interact(TARGET)
		lv.sparks(_light.global_position, TINT)
		lv._toast(text if text != "" else guide_name + " is free.")
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_light, "position:y", 9.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _light.visible = false)


func _physics_process(delta: float) -> void:
	_t += delta
	_light.rotation.y = 0.6 * sin(_t * 0.8)
	if not freed:
		_light.position.y = 1.25 + 0.1 * sin(_t * 2.0)
