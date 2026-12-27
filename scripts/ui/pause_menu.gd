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
## The practice yard only.
signal foes_pressed

## One of the six nights: no second tries.
var one_try := false
## The practice yard: nothing to restart, but enemies to call.
var practising := false
var settings_frame: PanelFrame = null
var stats_frame: PanelFrame = null
var _root: Control
var _resume: Button


## Whose moves the Moves page shows, on what device, with what button labels ("" hides it).
var hero_id := ""
var device := "kbd"
var labels: Dictionary = {}
var moves_frame: PanelFrame = null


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
	var v := UiKit.vbox(12)
	v.custom_minimum_size = Vector2(400, 0)
	center.add_child(v)
	v.add_child(UiKit.brush_label("PAUSED", 48, "red"))
	v.add_child(UiKit.label("Practice yard" if practising else str(Db.level(Game.level_id).get("name", "")), 24, UiKit.MUTED,
			HORIZONTAL_ALIGNMENT_CENTER))
	_resume = UiKit.brush_button("RESUME", 34, Vector2(400, 88))
	_resume.focus_mode = Control.FOCUS_ALL
	_resume.pressed.connect(func(): resume_pressed.emit())
	v.add_child(_resume)
	if practising:
		_add_button(v, "Call an enemy", "journal", func(): foes_pressed.emit())
	elif not one_try:
		_add_button(v, "Restart from checkpoint", "restart", func(): checkpoint_pressed.emit())
		_add_button(v, "Restart level", "restart", func(): restart_pressed.emit())
	if hero_id != "":
		_add_button(v, "Moves", "star", open_moves)
	_add_button(v, "Settings", "gear", open_settings)
	_add_button(v, "Back to camp" if practising else ("Give up the run" if one_try else "Quit to lobby"), "exit", func(): quit_pressed.emit())
	_resume.grab_focus.call_deferred()


func _add_button(parent: Control, text: String, icon: String, on_press: Callable) -> void:
	var b := UiKit.button(text, UiKit.PANEL_LIGHT, 24)
	b.icon = UiKit.icon(icon)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 30)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(on_press)
	parent.add_child(b)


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


## What the hero can do, with this player's buttons.
func open_moves() -> MovesPanel:
	if moves_frame != null and is_instance_valid(moves_frame):
		return moves_frame.get_meta("content") as MovesPanel
	var m := MovesPanel.new()
	m.setup(hero_id, device, labels, Game.save)
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	moves_frame = PanelFrame.make("Moves", m, vp)
	moves_frame.set_meta("content", m)
	moves_frame.closed.connect(func() -> void:
		moves_frame = null
		if _resume != null:
			_resume.grab_focus.call_deferred())
	_root.add_child(moves_frame)
	return m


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
	if moves_frame != null and is_instance_valid(moves_frame):
		moves_frame.close()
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
