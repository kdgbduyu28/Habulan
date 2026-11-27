class_name Bindings
extends RefCounted
## Control remapping over InputMap. save.settings.bindings holds the player's changes:
## {action: {"key": physical keycode}} replaces the action's keyboard key, {"joy": button}
## its gamepad button; the other device's events are kept. Applied at once and on boot
## (Game._ready); reset() restores the project.godot bindings.

## The actions the Controls list offers, in order.
const REMAPPABLE: PackedStringArray = [
	"move_forward", "move_back", "move_left", "move_right", "jump", "interact", "attack_light",
	"attack_heavy", "guard", "dodge", "lock_on", "aim", "skill", "quick_1", "quick_2", "pause",
]


## Applies every binding in `bindings` to InputMap.
static func apply(bindings: Variant) -> void:
	if not bindings is Dictionary:
		return
	for action in bindings:
		var b: Variant = bindings[action]
		if b is Dictionary:
			apply_one(str(action), b)


## Rebinds one action: {"key": keycode} swaps its keyboard key, {"joy": button} its button.
static func apply_one(action: String, b: Dictionary) -> void:
	if not InputMap.has_action(action):
		return
	if b.has("key"):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		var k := InputEventKey.new()
		k.physical_keycode = int(b.key) as Key
		InputMap.action_add_event(action, k)
	if b.has("joy"):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton:
				InputMap.action_erase_event(action, ev)
		var j := InputEventJoypadButton.new()
		j.button_index = int(b.joy) as JoyButton
		InputMap.action_add_event(action, j)


## Records `event` (a key or a pad button) as the new binding of `action` in `save`, applies it
## and returns true; any other event returns false.
static func bind(save: SaveGame, action: String, event: InputEvent) -> bool:
	var b := {}
	if event is InputEventKey:
		var ke := event as InputEventKey
		b = {"key": int(ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode)}
	elif event is InputEventJoypadButton:
		b = {"joy": int((event as InputEventJoypadButton).button_index)}
	else:
		return false
	var all: Variant = save.settings.get("bindings", {})
	var d: Dictionary = (all as Dictionary).duplicate(true) if all is Dictionary else {}
	var cur: Dictionary = d.get(action, {}) if d.get(action) is Dictionary else {}
	cur.merge(b, true)
	d[action] = cur
	save.settings["bindings"] = d
	apply_one(action, b)
	return true


## "Reset to defaults": the project.godot bindings come back and the saved ones are dropped.
static func reset(save: SaveGame) -> void:
	InputMap.load_from_project_settings()
	if save != null:
		save.settings["bindings"] = {}


## "Space / A"-style text for the Controls list: the action's first key and pad button.
static func describe(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	var key := ""
	var joy := ""
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and key == "":
			var ke := ev as InputEventKey
			var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			key = OS.get_keycode_string(code)
		elif ev is InputEventMouseButton and key == "":
			key = "Mouse %d" % int((ev as InputEventMouseButton).button_index)
		elif ev is InputEventJoypadButton and joy == "":
			joy = "Pad %d" % int((ev as InputEventJoypadButton).button_index)
		elif ev is InputEventJoypadMotion and joy == "":
			joy = "Axis %d" % int((ev as InputEventJoypadMotion).axis)
	var parts := PackedStringArray()
	for p in [key, joy]:
		if p != "":
			parts.append(p)
	return " / ".join(parts) if not parts.is_empty() else "—"
