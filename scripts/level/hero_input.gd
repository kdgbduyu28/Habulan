class_name HeroInput
extends RefCounted
## One input snapshot per physics frame: keyboard / gamepad via Input, touch merged in.
## `touch` (TouchControls3D, may be null) must offer: move: Vector2, held: Dictionary,
## take_pressed() / take_released() -> Array[String], take_cam_delta() -> Vector2.

const ACTIONS: PackedStringArray = [
	"interact", "jump", "attack_light", "attack_heavy", "guard", "dodge", "lock_on", "lock_next",
	"aim", "skill", "quick_1", "quick_2", "quick_3", "quick_4", "pause", "lock_release",
]
const MOUSE_RATE := 0.003
const MOUSE_ACTIONS: PackedStringArray = ["attack_light", "attack_heavy", "lock_next"]

var move := Vector2.ZERO
## Right stick, in rate units (per second scaling is the camera's job).
var cam := Vector2.ZERO
## Radians this frame from mouse and touch drag.
var cam_delta := Vector2.ZERO
var pressed: Dictionary = {}
var held: Dictionary = {}
var released: Dictionary = {}

var _mouse := Vector2.ZERO


func _init() -> void:
	for a in ACTIONS:
		pressed[a] = false
		held[a] = false
		released[a] = false


## Accumulates mouse motion; consumed by the next poll().
func add_mouse(rel: Vector2) -> void:
	var sens := 1.0
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var g: Node = (loop as SceneTree).root.get_node_or_null("Game")
		if g != null and "settings" in g:
			sens = float((g.settings as Dictionary).get("cam_sens", 1.0))
	_mouse += rel * MOUSE_RATE * sens


func poll(touch: Object) -> void:
	move = _vec("move_left", "move_right", "move_forward", "move_back")
	cam = _vec("cam_left", "cam_right", "cam_up", "cam_down")
	cam_delta = _mouse
	_mouse = Vector2.ZERO
	for a in ACTIONS:
		var known := InputMap.has_action(a)
		held[a] = known and Input.is_action_pressed(a)
		pressed[a] = known and Input.is_action_just_pressed(a)
		released[a] = known and Input.is_action_just_released(a)
	if touch == null:
		return
	# Touch also emulates a left mouse click (needed for UI Buttons); drop the
	# mouse-bound actions so a finger on the stick doesn't swing an attack.
	if "touch_active" in touch and touch.touch_active:
		for a in MOUSE_ACTIONS:
			held[a] = false
			pressed[a] = false
			released[a] = false
	var tm: Vector2 = touch.move
	if tm != Vector2.ZERO:
		move = tm.limit_length(1.0)
	var th: Dictionary = touch.held
	for a in th:
		if th[a]:
			held[a] = true
	for a in touch.take_pressed():
		pressed[a] = true
	for a in touch.take_released():
		released[a] = true
	cam_delta += touch.take_cam_delta()


static func _vec(neg_x: String, pos_x: String, neg_y: String, pos_y: String) -> Vector2:
	for a in [neg_x, pos_x, neg_y, pos_y]:
		if not InputMap.has_action(a):
			return Vector2.ZERO
	return Input.get_vector(neg_x, pos_x, neg_y, pos_y)
