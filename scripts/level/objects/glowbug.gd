class_name Glowbug
extends Node3D
## A runaway glowbug (marker `glowbug`: `quest`): it only shows while its quest is on, flees the
## hero inside its patch of the field, and is caught by touch. Level counts it for the quest.

const LEASH := 5.0  ## metres from home
const SCARE := 4.5
const SPEED := 4.3
const CATCH := 0.95
const COLOR := Color("#d8ff6a")

var marker_id := ""
var quest := ""
var target := "glowbug"

var _layout: LevelLayout = null
var _home := Vector3.ZERO
var _t := 0.0
var _check := 0.0
var _body: Node3D = null
var _caught := false


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	quest = str(m.get("quest", ""))
	target = str(m.get("target", "glowbug"))
	_layout = l
	var at := LayoutValidator.cell_of(m)
	_home = l.world_pos(at.x, at.y, float(LevelBuilder.floor_height(l.cell_at(at.x, at.y))))
	add_to_group("glowbug")
	_body = Node3D.new()
	_body.position.y = 0.7
	add_child(_body)
	var glow := LevelBuilder.box_mesh(Vector3(0.26, 0.26, 0.34), Vector3.ZERO, COLOR)
	glow.material_override = Toon.material(COLOR, false, COLOR)
	_body.add_child(glow)
	_body.add_child(LevelBuilder.box_mesh(Vector3(0.2, 0.2, 0.18), Vector3(0, 0.02, -0.24), Color("#3a2a20")))
	for s: float in [-1.0, 1.0]:
		var wing := LevelBuilder.box_mesh(Vector3(0.3, 0.02, 0.18), Vector3(s * 0.2, 0.16, 0), Color("#f4ffd0"))
		_body.add_child(wing)
	var light := OmniLight3D.new()
	light.light_color = COLOR
	light.omni_range = 4.0
	light.light_energy = 1.0
	_body.add_child(light)
	visible = false


## Out while its quest is accepted and not finished.
func wanted() -> bool:
	if quest == "":
		return true
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	var s := level._save() if level != null else null
	if s == null:
		return false
	var st := QuestBook.state(s, quest)
	return bool(st.get("accepted", false)) and not bool(st.get("done", false))


func _physics_process(delta: float) -> void:
	if _caught:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		visible = wanted()
	if not visible:
		return
	_t += delta
	_body.position.y = 0.7 + 0.16 * sin(_t * 5.0)
	var hero := Hero.current(get_tree())
	if hero == null:
		return
	var away := global_position - hero.global_position
	var dy := absf(away.y)
	away.y = 0.0
	if away.length() < CATCH and dy < 1.2:
		catch_it()
		return
	if away.length() < SCARE and dy < 2.0:
		_flee(away.normalized() if away.length() > 0.01 else Vector3.FORWARD, delta)


## Straight away from the hero, or along the edge of its patch when that way is shut.
func _flee(dir: Vector3, delta: float) -> void:
	for turn: float in [0.0, 0.8, -0.8, 1.5, -1.5]:
		var d := dir.rotated(Vector3.UP, turn)
		var to := global_position + d * SPEED * delta
		if can_be(to + d * 0.35):
			global_position = to
			_body.rotation.y = atan2(-d.x, -d.z)
			return


func can_be(p: Vector3) -> bool:
	if Vector2(p.x - _home.x, p.z - _home.z).length() > LEASH:
		return false
	var c := _layout.cell_at(floori(p.x / _layout.cell), floori(p.z / _layout.cell))
	return str(c.get("piece", "")) == "floor" and absf(float(int(c.get("h", 0))) - _home.y) < 0.1


func catch_it() -> void:
	if _caught:
		return
	set_caught()
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("catch_glowbug"):
		level.call("catch_glowbug", self)


func set_caught() -> void:
	_caught = true
	visible = false
