class_name TouchRouter
extends RefCounted
## Maps touch finger indices to button actions (pure, no Input calls). Each finger holds
## at most one button; sliding a finger off its button releases only that button.

const STICK_X := 0.35
const STICK_Y := 0.5

var _buttons: Dictionary  # action -> Rect2
var _fingers := {}        # finger index -> action


func _init(buttons: Dictionary = {}) -> void:
	_buttons = buttons


func set_buttons(buttons: Dictionary) -> void:
	_buttons = buttons


## A finger went down at pos. Returns the action it pressed, or "" when it hit no button.
func press(index: int, pos: Vector2) -> String:
	for action in _buttons:
		if (_buttons[action] as Rect2).has_point(pos):
			_fingers[index] = action
			return action
	return ""


## A finger moved. Returns the action released because it left its button, else "".
func move(index: int, pos: Vector2) -> String:
	if not _fingers.has(index):
		return ""
	var action: String = _fingers[index]
	if (_buttons[action] as Rect2).has_point(pos):
		return ""
	_fingers.erase(index)
	return action


## A finger lifted. Returns the action it was holding, else "".
func release(index: int) -> String:
	if not _fingers.has(index):
		return ""
	var action: String = _fingers[index]
	_fingers.erase(index)
	return action


## Actions currently held by at least one finger.
func held() -> Array:
	var out: Array = []
	for i in _fingers:
		if not _fingers[i] in out:
			out.append(_fingers[i])
	return out


func is_held(action: String) -> bool:
	return _fingers.values().has(action)


## Directions the stick vector (-1..1 per axis) maps to.
static func stick_actions(v: Vector2) -> Array:
	var out: Array = []
	if v.x < -STICK_X:
		out.append("move_left")
	elif v.x > STICK_X:
		out.append("move_right")
	if v.y < -STICK_Y:
		out.append("aim_up")
	elif v.y > STICK_Y:
		out.append("crouch")
	return out
