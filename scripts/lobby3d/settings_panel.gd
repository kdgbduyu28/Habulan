class_name SettingsPanel
extends VBoxContainer
## Settings (the lobby's, also opened from the pause menu), grouped Camera, Combat, Sound, On
## screen, Graphics and Controls. Every change goes to Game.save.settings, is applied and
## persisted. Controls is the remap list: pressing a row waits for the next key or pad button
## (Esc cancels) and writes bindings[action] (Bindings.bind); "Reset to defaults" restores the
## project.godot bindings. Tapping the version label 5 times asks for the hidden stats screen.

signal stats_requested

## Slider key -> [min, max, step, shown as %].
const SLIDERS := {
	"cam_sens": [0.3, 2.0, 0.1, false],
	"cam_distance": [0.7, 1.4, 0.05, true],
	"music_vol": [0.0, 1.0, 0.05, true],
	"sfx_vol": [0.0, 1.0, 0.05, true],
	"render_scale": [0.5, 1.0, 0.05, true],
}
const VERSION_TAPS := 5
const CHOICES := {
	"difficulty": ["normal", "story"],
	"subtitle_size": ["small", "normal", "large"],
	"enemy_bars": ["always", "combat", "locked"],
	"quality": ["", "low", "high"],
	"shadows": ["auto", "off", "low", "high"],
	"antialias": ["auto", "off", "2x", "4x"],
	"fps_limit": ["off", "30", "60", "120"],
}
## Choices whose stored word isn't what the button says.
const CHOICE_TEXT := {
	"enemy_bars": {"combat": "In combat", "locked": "Locked enemy"},
	"fps_limit": {"30": "30 FPS", "60": "60 FPS", "120": "120 FPS"},
}

var save: SaveGame
## The action waiting for its new key / button, or "".
var waiting_for := ""
var version_button: Button
## The visible Cancel of the row being captured (touch can't press Esc), else null.
var cancel_button: Button = null
## Setting key -> its CheckButton, HSlider or choice Button.
var controls: Dictionary = {}
var _body: VBoxContainer
var _taps := 0


func setup(p_save: SaveGame) -> void:
	save = p_save
	_body = MenuKit.scroll_body(self)
	_rebuild()


func initial_focus() -> Control:
	var list := UiKit.focusables(_body)
	return list[0] if not list.is_empty() else null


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
	controls.clear()
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_group("Camera")
	_slider("cam_sens", "Camera sensitivity")
	_slider("cam_distance", "Camera distance")
	_toggle("cam_invert_y", "Invert camera Y")
	_toggle("cam_recenter", "Swing behind me when I run")
	_toggle("shake", "Camera shake")
	_group("Combat")
	_choice("difficulty", "Difficulty")
	_toggle("aim_assist", "Aim assist")
	_toggle("touch_auto_lock", "Touch lock-on auto-acquire")
	_toggle("vibration", "Vibration")
	_group("On screen")
	_choice("enemy_bars", "Enemy health bars")
	_toggle("damage_numbers", "Damage numbers")
	_toggle("low_health_pulse", "Low health warning")
	_toggle("control_tips", "Tutorial tips")
	_choice("subtitle_size", "Subtitle size")
	_group("Sound")
	_toggle("music", "Music")
	_slider("music_vol", "Music volume")
	_toggle("sfx", "Sound effects")
	_slider("sfx_vol", "Sound effects volume")
	_group("Graphics")
	_choice("quality", "Quality")
	_choice("shadows", "Shadows")
	_slider("render_scale", "Resolution")
	_toggle("auto_scale", "Lower it when the game slows down")
	if Display.handheld:
		_toggle("steady_pace", "Hold an even 30 FPS when 60 is out of reach")
	_choice("antialias", "Smooth edges (anti-aliasing)")
	_choice("fps_limit", "FPS limit")
	_toggle("show_fps", "Show FPS")
	if Display.can_fullscreen():
		_toggle("fullscreen", "Full screen")
	_group("Controls")
	for action in Bindings.REMAPPABLE:
		var row := _labelled(str(action).replace("_", " ").capitalize())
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
	version_button.add_theme_font_override("font", UiKit.font())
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
	cb.add_theme_font_override("font", UiKit.font())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"font_focus_color"]:
		cb.add_theme_color_override(state, UiKit.TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		cb.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	cb.add_theme_stylebox_override("focus", UiKit.focus_ring(10))
	if UiKit.icon("toggle_on") != null:
		cb.add_theme_icon_override("checked", UiKit.icon("toggle_on"))
		cb.add_theme_icon_override("unchecked", UiKit.icon("toggle_off"))
	cb.toggled.connect(func(on: bool) -> void: set_value(key, on))
	_body.add_child(cb)
	controls[key] = cb


func _slider(key: String, text: String) -> void:
	var def: Array = SLIDERS[key]
	var row := _labelled(text)
	var sl := HSlider.new()
	sl.min_value = def[0]
	sl.max_value = def[1]
	sl.step = def[2]
	# The wheel scrolls the list, not the slider under the pointer.
	sl.scrollable = false
	sl.custom_minimum_size = Vector2(300, UiKit.TOUCH)
	sl.focus_mode = Control.FOCUS_ALL
	sl.add_theme_stylebox_override("slider", UiKit.box(UiKit.INK, 6, 0, Color.TRANSPARENT, 5))
	sl.add_theme_stylebox_override("grabber_area", UiKit.box(UiKit.ACCENT, 6, 0, Color.TRANSPARENT, 5))
	sl.add_theme_stylebox_override("grabber_area_highlight", UiKit.box(UiKit.ACCENT.lightened(0.2), 6, 0, Color.TRANSPARENT, 5))
	sl.add_theme_stylebox_override("focus", UiKit.focus_ring(10))
	if UiKit.icon("knob") != null:
		sl.add_theme_icon_override("grabber", UiKit.icon("knob"))
		sl.add_theme_icon_override("grabber_highlight", UiKit.icon("knob"))
	sl.value = clampf(float(save.settings.get(key, 1.0)), def[0], def[1])
	var value := UiKit.label(_slider_text(key, sl.value), 20, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	value.custom_minimum_size = Vector2(70, 0)
	sl.value_changed.connect(func(v: float) -> void:
		value.text = _slider_text(key, v)
		set_value(key, v))
	row.add_child(sl)
	row.add_child(value)
	controls[key] = sl


static func _slider_text(key: String, v: float) -> String:
	return "%d%%" % roundi(v * 100.0) if (SLIDERS[key] as Array)[3] else "%.1f" % v


## A row with its name at the left; the caller adds the control.
func _labelled(text: String) -> HBoxContainer:
	var row := UiKit.hbox(12)
	_body.add_child(row)
	var l := UiKit.label(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


## A button that cycles through CHOICES[key].
func _choice(key: String, text: String) -> void:
	var row := _labelled(text)
	var cur := str(save.settings.get(key, SaveGame.SETTINGS_DEFAULTS.get(key, "")))
	var b := UiKit.button(choice_text(key, cur), UiKit.PANEL_LIGHT, 20, 200)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cycle_choice.bind(key))
	row.add_child(b)
	controls[key] = b


func cycle_choice(key: String) -> void:
	var opts: Array = CHOICES.get(key, [])
	if opts.is_empty():
		return
	var i := opts.find(str(save.settings.get(key, opts[0])))
	set_value(key, opts[(i + 1) % opts.size()])
	(controls[key] as Button).text = choice_text(key, str(save.settings[key]))


static func choice_text(key: String, v: String) -> String:
	var words: Dictionary = CHOICE_TEXT.get(key, {})
	return str(words[v]) if words.has(v) else ("Auto" if v == "" else v.capitalize())
