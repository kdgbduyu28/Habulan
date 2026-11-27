class_name SettingsPanel
extends VBoxContainer
## Settings (the lobby's, also opened from the pause menu), grouped Camera, Combat,
## Display / Audio and Controls. Every change goes to Game.save.settings, is applied and
## persisted. Controls is the remap list: pressing a row waits for the next key or pad button
## (Esc cancels) and writes bindings[action] (Bindings.bind); "Reset to defaults" restores the
## project.godot bindings. Tapping the version label 5 times asks for the hidden stats screen.

signal stats_requested

const SENS_MIN := 0.3
const SENS_MAX := 2.0
const VERSION_TAPS := 5
const CHOICES := {
	"difficulty": ["normal", "story"],
	"subtitle_size": ["small", "normal", "large"],
	"quality": ["", "low", "high"],
}

var save: SaveGame
## The action waiting for its new key / button, or "".
var waiting_for := ""
var version_button: Button
## The visible Cancel of the row being captured (touch can't press Esc), else null.
var cancel_button: Button = null
var _body: VBoxContainer
var _taps := 0


func setup(p_save: SaveGame) -> void:
	save = p_save
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = UiKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_rebuild()


func set_value(key: String, value: Variant) -> void:
	save.settings[key] = value
	Game.apply_settings()
	Game.persist()


## The hidden stats screen: 5 taps on the version label.
func tap_version() -> void:
	_taps += 1
	if _taps >= VERSION_TAPS:
		_taps = 0
		stats_requested.emit()


## Waits for the next key or pad button for `action`.
func start_capture(action: String) -> void:
	waiting_for = action
	_rebuild()


func cancel_capture() -> void:
	waiting_for = ""
	_rebuild()


## Takes `event` as the binding being captured. True when it was used (or cancelled it).
func capture(event: InputEvent) -> bool:
	if waiting_for == "" or not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		cancel_capture()
		return true
	if Bindings.bind(save, waiting_for, event):
		waiting_for = ""
		Game.persist()
		_rebuild()
		return true
	return false


func reset_bindings() -> void:
	Bindings.reset(save)
	waiting_for = ""
	Game.persist()
	_rebuild()


func _input(event: InputEvent) -> void:
	if waiting_for != "" and capture(event):
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	var idx := UiKit.focus_index(_body)
	cancel_button = null
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_group("Camera")
	_slider("cam_sens", "Camera sensitivity")
	_toggle("cam_invert_y", "Invert camera Y")
	_toggle("shake", "Camera shake")
	_group("Combat")
	_choice("difficulty", "Difficulty")
	_toggle("aim_assist", "Aim assist")
	_toggle("touch_auto_lock", "Touch lock-on auto-acquire")
	_toggle("damage_numbers", "Damage numbers")
	_toggle("vibration", "Vibration")
	_group("Display / Audio")
	_toggle("music", "Music")
	_toggle("sfx", "Sound effects")
	_choice("subtitle_size", "Subtitle size")
	_choice("quality", "Quality")
	_group("Controls")
	for action in Bindings.REMAPPABLE:
		var row := UiKit.hbox(12)
		_body.add_child(row)
		var l := UiKit.label(str(action).replace("_", " ").capitalize(), 20)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var text := "Press a key or button…" if waiting_for == action else Bindings.describe(action)
		var b := UiKit.button(text, UiKit.ACCENT if waiting_for == action else UiKit.PANEL_LIGHT, 18, 300)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(start_capture.bind(str(action)))
		row.add_child(b)
		if waiting_for == action:
			var cancel := UiKit.button("Cancel", UiKit.PANEL_LIGHT, 18, 130)
			cancel.focus_mode = Control.FOCUS_ALL
			cancel.pressed.connect(cancel_capture)
			row.add_child(cancel)
			cancel_button = cancel
	var reset := UiKit.button("Reset to defaults", UiKit.DANGER, 20, 260)
	reset.focus_mode = Control.FOCUS_ALL
	reset.pressed.connect(reset_bindings)
	_body.add_child(reset)
	version_button = Button.new()
	version_button.flat = true
	version_button.text = "Habulan %s" % Game.VERSION
	version_button.focus_mode = Control.FOCUS_NONE
	version_button.add_theme_color_override("font_color", UiKit.MUTED)
	version_button.pressed.connect(tap_version)
	_body.add_child(version_button)
	UiKit.restore_focus(_body, idx)


func _group(title: String) -> void:
	_body.add_child(UiKit.label(title, 26, UiKit.ACCENT))


func _toggle(key: String, text: String) -> void:
	var cb := CheckButton.new()
	cb.text = text
	cb.button_pressed = bool(save.settings.get(key, SaveGame.SETTINGS_DEFAULTS.get(key, false)))
	cb.focus_mode = Control.FOCUS_ALL
	cb.custom_minimum_size = Vector2(0, UiKit.TOUCH)
	cb.add_theme_font_size_override("font_size", 20)
	cb.toggled.connect(func(on: bool) -> void: set_value(key, on))
	_body.add_child(cb)


func _slider(key: String, text: String) -> void:
	var row := UiKit.hbox(12)
	_body.add_child(row)
	var l := UiKit.label(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var value := UiKit.label("", 20, UiKit.MUTED)
	var sl := HSlider.new()
	sl.min_value = SENS_MIN
	sl.max_value = SENS_MAX
	sl.step = 0.1
	sl.custom_minimum_size = Vector2(260, UiKit.TOUCH)
	sl.focus_mode = Control.FOCUS_ALL
	sl.value = clampf(float(save.settings.get(key, 1.0)), SENS_MIN, SENS_MAX)
	value.text = "%.1f" % sl.value
	sl.value_changed.connect(func(v: float) -> void:
		value.text = "%.1f" % v
		set_value(key, clampf(v, SENS_MIN, SENS_MAX)))
	row.add_child(sl)
	row.add_child(value)


## A button that cycles through CHOICES[key].
func _choice(key: String, text: String) -> void:
	var row := UiKit.hbox(12)
	_body.add_child(row)
	var l := UiKit.label(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var cur := str(save.settings.get(key, SaveGame.SETTINGS_DEFAULTS.get(key, "")))
	var b := UiKit.button(_choice_text(cur), UiKit.PANEL_LIGHT, 20, 200)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cycle_choice.bind(key))
	row.add_child(b)


func cycle_choice(key: String) -> void:
	var opts: Array = CHOICES.get(key, [])
	if opts.is_empty():
		return
	var i := opts.find(str(save.settings.get(key, opts[0])))
	set_value(key, opts[(i + 1) % opts.size()])
	_rebuild()


static func _choice_text(v: String) -> String:
	return "Auto" if v == "" else v.capitalize()
