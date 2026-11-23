class_name SettingsPanel
extends VBoxContainer
## Music, SFX and quality, saved to save.settings and applied at once. Tapping the version
## label five times opens the hidden playtest stats.

signal stats_requested

const TAPS_NEEDED := 5
const TAP_WINDOW_MS := 3000
const QUALITY := [["", "Auto"], ["low", "Low"], ["high", "High"]]

var _taps := 0
var _first_tap_ms := 0
var _music: Button
var _sfx: Button
var _quality_row: HBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_music = _toggle("Music", "music")
	_sfx = _toggle("Sound effects", "sfx")
	add_child(UiKit.label("Quality", 24, UiKit.TEXT))
	_quality_row = UiKit.hbox(8)
	add_child(_quality_row)
	_rebuild_quality()
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(spacer)
	var ver := UiKit.label("Habulan v%s" % str(ProjectSettings.get_setting("application/config/version", "0")), 18, UiKit.MUTED)
	ver.mouse_filter = Control.MOUSE_FILTER_STOP
	ver.custom_minimum_size = Vector2(0, 40)
	ver.gui_input.connect(_on_version_input)
	add_child(ver)


func _toggle(label: String, key: String) -> Button:
	var b := UiKit.button("", UiKit.PANEL_LIGHT, 24)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 64)
	b.pressed.connect(func():
		Game.save.settings[key] = not bool(Game.save.settings.get(key, true))
		_apply()
		_sync(b, label, key))
	_sync(b, label, key)
	add_child(b)
	return b


func _sync(b: Button, label: String, key: String) -> void:
	b.text = "%s: %s" % [label, "On" if bool(Game.save.settings.get(key, true)) else "Off"]


func _rebuild_quality() -> void:
	for c in _quality_row.get_children():
		_quality_row.remove_child(c)
		c.queue_free()
	var cur := str(Game.save.settings.get("quality", ""))
	for q in QUALITY:
		var key: String = q[0]
		var b := UiKit.button(q[1], UiKit.ACCENT if key == cur else UiKit.PANEL_LIGHT, 22)
		b.focus_mode = Control.FOCUS_ALL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Game.save.settings["quality"] = key
			_apply()
			_rebuild_quality())
		_quality_row.add_child(b)


func _apply() -> void:
	Game.apply_settings()
	Game.persist()


func _on_version_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var now := Time.get_ticks_msec()
	if _taps == 0 or now - _first_tap_ms > TAP_WINDOW_MS:
		_taps = 0
		_first_tap_ms = now
	_taps += 1
	if _taps >= TAPS_NEEDED:
		_taps = 0
		stats_requested.emit()
