class_name PauseMenu
extends CanvasLayer
## Pause overlay: Resume, Restart from checkpoint, Restart level, Settings (the lobby's settings
## panel) and Quit to lobby. The Level pauses the tree before adding it; it keeps running while
## paused (process_mode ALWAYS). Esc / Start / Back close the settings panel when it is open,
## else resume; Enter / A activates the focused button, so it works with mouse, touch,
## keyboard and gamepad.

signal resume_pressed
signal checkpoint_pressed
signal restart_pressed
signal quit_pressed

var settings_frame: PanelFrame = null
var stats_frame: PanelFrame = null
var _root: Control
var _resume: Button


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "PauseMenu"


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UiKit.dimmer(0.65))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 28)
	center.add_child(panel)
	var v := UiKit.vbox(14)
	v.custom_minimum_size = Vector2(340, 0)
	panel.add_child(v)
	v.add_child(UiKit.label("PAUSED", 48, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	_resume = UiKit.button("Resume", UiKit.ACCENT, 28)
	_resume.pressed.connect(func(): resume_pressed.emit())
	v.add_child(_resume)
	var checkpoint := UiKit.button("Restart from checkpoint", UiKit.PANEL_LIGHT, 24)
	checkpoint.pressed.connect(func(): checkpoint_pressed.emit())
	v.add_child(checkpoint)
	var restart := UiKit.button("Restart level", UiKit.DANGER, 24)
	restart.pressed.connect(func(): restart_pressed.emit())
	v.add_child(restart)
	var settings := UiKit.button("Settings", UiKit.PANEL_LIGHT, 24)
	settings.pressed.connect(open_settings)
	v.add_child(settings)
	var quit := UiKit.button("Quit to lobby", UiKit.PANEL_LIGHT, 24)
	quit.pressed.connect(func(): quit_pressed.emit())
	v.add_child(quit)
	for b: Button in [_resume, checkpoint, restart, settings, quit]:
		b.focus_mode = Control.FOCUS_ALL
	_resume.grab_focus.call_deferred()


## The same settings panel as the lobby's, over the pause menu.
func open_settings() -> SettingsPanel:
	if settings_frame != null and is_instance_valid(settings_frame):
		return settings_frame.get_meta("content") as SettingsPanel
	var s := SettingsPanel.new()
	s.setup(Game.save)
	s.stats_requested.connect(_open_stats)
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	settings_frame = PanelFrame.make("Settings", s, vp)
	settings_frame.set_meta("content", s)
	settings_frame.closed.connect(_on_settings_closed)
	_root.add_child(settings_frame)
	settings_frame.close_button.grab_focus.call_deferred()
	return s


func _open_stats() -> void:
	var p := StatsPanel.new()
	p.setup(Game.save)
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	stats_frame = PanelFrame.make("Playtest stats", p, vp)
	stats_frame.closed.connect(func() -> void: stats_frame = null)
	_root.add_child(stats_frame)
	stats_frame.close_button.grab_focus.call_deferred()


func _on_settings_closed() -> void:
	settings_frame = null
	if _resume != null:
		_resume.grab_focus.call_deferred()


## Back / Esc: closes the settings panel first, else resumes.
func back() -> void:
	if stats_frame != null and is_instance_valid(stats_frame):
		stats_frame.close()
		return
	if settings_frame != null and is_instance_valid(settings_frame):
		settings_frame.close()
		return
	resume_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# ui_accept is left to the focused button.
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
