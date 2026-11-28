class_name Switch
extends Node3D
## A post (or a hanging rope) that a hit turns on. `hold` 0 latches; otherwise it stays on for
## `hold` seconds after the last hit. Only hits whose source is in `allowed` count. Lockable,
## so Nene and Teks can aim at it (lock-on only picks it when no enemy is lockable; a latched one leaves "lockable").

signal active_changed(on: bool)

const COLOR := Color("#c9b458")
const ROPE_TOP := 2.6

var marker_id := ""
var hold := 0.0
var allowed: Array = PuzzleLogic.ALL_SOURCES.duplicate()
var style := "post"
## Save flag this switch sets when it turns on (`sets_flag`), through Level.set_flag.
var sets_flag := ""
## The toast when it sets its flag (`flag_text`; "" uses Level's default).
var flag_text := ""

var _active := false
var _t_left := 0.0
var _knob: MeshInstance3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	hold = maxf(0.0, float(m.get("hold", 0.0)))
	style = "rope" if str(m.get("style", "post")) == "rope" else "post"
	allowed = PuzzleLogic.switch_accepts(m)
	sets_flag = str(m.get("sets_flag", ""))
	flag_text = str(m.get("flag_text", ""))
	var knob_y := 1.0
	if style == "rope":
		knob_y = ROPE_TOP - 0.9
		add_child(LevelBuilder.box_mesh(Vector3(0.06, 0.8, 0.06), Vector3(0, ROPE_TOP - 0.4, 0), COLOR.darkened(0.3)))
		add_child(LevelBuilder.box_mesh(Vector3(0.5, 0.08, 0.08), Vector3(0, ROPE_TOP, 0), Color("#5b4636")))
	else:
		add_child(LevelBuilder.box_mesh(Vector3(0.18, 0.9, 0.18), Vector3(0, 0.45, 0), Color("#5b4636")))
	_knob = LevelBuilder.box_mesh(Vector3(0.34, 0.34, 0.34), Vector3(0, knob_y, 0), COLOR)
	add_child(_knob)
	add_child(LevelBuilder.make_hurtbox(self, Vector3(0.9, 0.9, 0.9), Vector3(0, knob_y, 0)))
	add_to_group("lockable")


func lock_point() -> Vector3:
	return global_position + Vector3(0, ROPE_TOP - 0.9 if style == "rope" else 1.0, 0)


func is_alive() -> bool:
	return true


func is_object() -> bool:
	return true


func is_active() -> bool:
	return _active


## A gust counts only when `accepts` lists "gust" (PuzzleLogic.switch_source).
func take_hit(info: HitInfo) -> void:
	if info == null or not PuzzleLogic.accepts(allowed, PuzzleLogic.switch_source(info.source, info.element)):
		return
	_t_left = hold
	_set_active(true)


func _physics_process(delta: float) -> void:
	if not _active or hold <= 0.0:
		return
	var r := PuzzleLogic.switch_tick(_active, _t_left, delta, hold)
	_t_left = float(r[1])
	if not bool(r[0]):
		_set_active(false)


func _set_active(on: bool) -> void:
	if on == _active:
		return
	_active = on
	if on and hold <= 0.0 and is_in_group("lockable"):
		remove_from_group("lockable")  # latched for good: nothing left to lock onto
	if _knob != null:
		_knob.material_override = Toon.material(COLOR, true, COLOR) if on else Toon.material(COLOR)
	if on and sets_flag != "" and is_inside_tree():
		var level := get_tree().get_first_node_in_group("level")
		if level != null and level.has_method("set_flag"):
			level.call("set_flag", sets_flag, flag_text)
	active_changed.emit(on)
