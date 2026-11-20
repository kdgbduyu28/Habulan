class_name PauseMenu
extends CanvasLayer
## Pause: Resume, Retreat (in a dungeon) or Title (on the overworld), sound, quality.

signal retreat_pressed
signal title_pressed

var in_dungeon := false
var _box: VBoxContainer
var _music: Button
var _sfx: Button
var _quality: Button


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_child(UiKit.dimmer(0.65))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UiKit.panel()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	_box = UiKit.vbox(14)
	panel.add_child(_box)
	_box.add_child(UiKit.label("Paused", 40, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var resume := UiKit.button("Resume", UiKit.ACCENT, 28)
	resume.pressed.connect(close)
	_box.add_child(resume)
	var leave := UiKit.button("Retreat to the field", UiKit.DANGER, 24)
	leave.name = "Leave"
	leave.pressed.connect(_on_leave)
	_box.add_child(leave)
	_box.add_child(UiKit.label("You keep everything you've picked up.", 18, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UiKit.hbox(10)
	_box.add_child(row)
	_music = UiKit.button("", UiKit.PANEL_LIGHT, 20)
	_music.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music.pressed.connect(func(): _toggle("music"))
	row.add_child(_music)
	_sfx = UiKit.button("", UiKit.PANEL_LIGHT, 20)
	_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx.pressed.connect(func(): _toggle("sfx"))
	row.add_child(_sfx)
	_quality = UiKit.button("", UiKit.PANEL_LIGHT, 20)
	_quality.pressed.connect(_toggle_quality)
	_box.add_child(_quality)


func open(p_in_dungeon: bool) -> void:
	in_dungeon = p_in_dungeon
	var leave: Button = _box.get_node("Leave")
	leave.text = "Retreat to the field" if in_dungeon else "Back to title"
	_box.get_child(3).visible = in_dungeon
	_refresh()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func _on_leave() -> void:
	close()
	if in_dungeon:
		retreat_pressed.emit()
	else:
		Game.persist()
		title_pressed.emit()


func _toggle(key: String) -> void:
	Game.save.settings[key] = not bool(Game.save.settings.get(key, true))
	Audio.apply_settings(Game.save.settings)
	Game.persist()
	_refresh()


func _toggle_quality() -> void:
	var q := "low" if Display.profile() == "high" else "high"
	Game.save.settings.quality = q
	Display.apply_profile(q)
	Game.persist()
	_refresh()


func _refresh() -> void:
	_music.text = "Music: %s" % ("On" if Game.save.settings.get("music", true) else "Off")
	_sfx.text = "Sound: %s" % ("On" if Game.save.settings.get("sfx", true) else "Off")
	_quality.text = "Graphics: %s (shadows %s)" % [Display.profile().capitalize(),
		"on" if Display.shadows_enabled() else "off"]


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
