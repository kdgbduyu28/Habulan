class_name PauseMenu
extends CanvasLayer
## Pause overlay. The Level pauses the tree before adding it; it keeps running while paused
## (process_mode ALWAYS). Esc / Start resume; Enter / A activates the focused button, so it works with mouse, touch,
## keyboard and gamepad.

signal resume_pressed
signal checkpoint_pressed
signal restart_pressed
signal picker_pressed
signal quit_pressed


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "PauseMenu"


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UiKit.dimmer(0.65))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 28)
	center.add_child(panel)
	var v := UiKit.vbox(14)
	v.custom_minimum_size = Vector2(340, 0)
	panel.add_child(v)
	v.add_child(UiKit.label("PAUSED", 48, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var resume := UiKit.button("Resume", UiKit.ACCENT, 28)
	resume.pressed.connect(func(): resume_pressed.emit())
	v.add_child(resume)
	var checkpoint := UiKit.button("Restart from checkpoint", UiKit.PANEL_LIGHT, 24)
	checkpoint.pressed.connect(func(): checkpoint_pressed.emit())
	v.add_child(checkpoint)
	var restart := UiKit.button("Restart level", UiKit.DANGER, 24)
	restart.pressed.connect(func(): restart_pressed.emit())
	v.add_child(restart)
	var quit := UiKit.button("Quit to lobby", UiKit.PANEL_LIGHT, 24)
	quit.pressed.connect(func(): quit_pressed.emit())
	v.add_child(quit)
	var picker := UiKit.button("Back to picker", UiKit.PANEL_LIGHT, 24)
	picker.pressed.connect(func(): picker_pressed.emit())
	v.add_child(picker)
	for b: Button in [resume, checkpoint, restart, quit, picker]:
		b.focus_mode = Control.FOCUS_ALL
	resume.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	# ui_accept is left to the focused button (Resume / Restart from checkpoint / Restart level).
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume_pressed.emit()
