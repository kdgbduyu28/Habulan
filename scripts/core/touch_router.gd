class_name TouchRouter
extends RefCounted
## Maps touch finger indices to button actions (pure, no Input calls). Each finger holds
## at most one button; sliding a finger off its button releases only that button.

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
	if not _buttons.has(action):
		_fingers.erase(index)
		return action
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


## Number of fingers currently holding a button.
func active_fingers() -> int:
	return _fingers.size()


## Releases every held button. Returns the actions that were held (one per finger).
func release_all() -> Array:
	var out: Array = []
	for i in _fingers:
		out.append(_fingers[i])
	_fingers.clear()
	return out


## Drops every finger holding this action (e.g. its button is about to disappear).
func release_action(action: String) -> void:
	for i in _fingers.keys():
		if _fingers[i] == action:
			_fingers.erase(i)
