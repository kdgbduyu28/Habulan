class_name LostFolk
extends Node3D
## Someone who lost the way (marker `lost_folk`: `look`, `name`, `color`, `to` [col, row],
## `target`). Asked, they walk behind the hero in the hero's own footsteps until they see `to`, and
## go home from there; that counts once for the quest target. Nothing hurts them.

const GAP := 1.9
const SPEED := 5.6
const HOME := 5.0

var marker_id := ""
var display_name := ""
var target := ""

var _home := Vector3.ZERO
var _figure: Figure = null
var _area: Ask = null
var _steps := PackedVector3Array()
var _state := "lost"
var _yaw := 0.0


class Ask extends Area3D:
	var folk: LostFolk = null

	func prompt() -> String:
		return "Show the way" if prompt_enabled() else "Not now"

	func prompt_enabled() -> bool:
		return folk != null and is_inside_tree() and not Npc.enemy_threat(get_tree(), global_position)

	func interact(_hero: Hero) -> void:
		if prompt_enabled():
			folk.follow()


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	display_name = str(m.get("name", "Woodcutter"))
	target = str(m.get("target", ""))
	_yaw = deg_to_rad(float(m.get("facing", 0.0)))
	var to := LayoutValidator.to_cell(m)
	_home = l.world_pos(to.x, to.y, float(LevelBuilder.floor_height(l.cell_at(to.x, to.y))))
	add_to_group("lost_folk")
	_figure = Figure.new()
	_figure.rotation.y = _yaw
	add_child(_figure)
	var col := Db.hex_color(str(m.get("color", "#8a7a5a")), Color("#8a7a5a"))
	var look := str(m.get("look", ""))
	if look != "" and not Db.look(look).is_empty():
		_figure.setup_model(look, 1.05, col)
	else:
		_figure.setup(col, 1.05)
	var label := Label3D.new()
	if UiKit.font() != null:
		label.font = UiKit.font()
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.outline_size = 8
	label.pixel_size = 0.01
	label.position.y = 1.55
	add_child(label)
	_area = Ask.new()
	_area.folk = self
	_area.collision_layer = 32
	_area.collision_mask = 0
	_area.monitoring = false
	_area.add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.2
	cs.shape = sph
	cs.position.y = 0.6
	_area.add_child(cs)
	add_child(_area)


func state() -> String:
	return _state


func follow() -> void:
	if _state != "lost":
		return
	_state = "following"
	_area.remove_from_group("interactable")
	_area.set_deferred("monitorable", false)
	_steps = PackedVector3Array([global_position])
	_say("%s: Oh, thank goodness. Right behind you." % display_name)
	Audio.sfx("page")


func _say(text: String) -> void:
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv != null:
		lv._toast(text)


func _physics_process(delta: float) -> void:
	if _state == "lost" or _state == "home":
		_figure.locomote("idle")
		return
	var hero := Hero.current(get_tree())
	var goal := _home
	if _state == "following" and hero != null:
		if hero.is_on_floor() and hero.global_position.distance_to(_steps[_steps.size() - 1]) > 0.6:
			_steps.append(hero.global_position)
		if hero.global_position.distance_to(global_position) > 26.0:  # left far behind, or the hero woke at a camp
			global_position = hero.last_safe
			_steps = PackedVector3Array([hero.last_safe])
		if global_position.distance_to(_home) < HOME:
			_arrive()
			return
		if hero.global_position.distance_to(global_position) < GAP:
			_figure.locomote("idle")
			return
		goal = _steps[0]
	var d := goal - global_position
	if d.length() < 0.15:
		if _state == "going":
			_state = "home"
			_figure.rotation.y = _yaw
		elif _steps.size() > 1:
			_steps.remove_at(0)
		else:
			_figure.locomote("idle")
		return
	global_position += d.normalized() * minf(SPEED * delta, d.length())
	if Vector2(d.x, d.z).length() > 0.02:
		_figure.rotation.y = lerp_angle(_figure.rotation.y, atan2(-d.x, -d.z), 0.25)
	_figure.locomote("run", SPEED)


func _arrive() -> void:
	_state = "going"
	_say("%s: I know this place! Thank you." % display_name)
	Audio.sfx("quest_done")
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null and target != "":
		lv.quest_interact(target)
