class_name DialogueBox
extends CanvasLayer
## Dialogue player for a simple list of {speaker, text} lines: portrait, speaker, text.
## Tap / ui_accept to advance, Skip to finish. Pauses the game while open (works paused).

signal finished

## Group of every dialogue that is on screen (StageFlow won't open the pause menu over one).
const OPEN_GROUP := "dialogue_open"

var _lines: Array = []
var _i := 0
var _panel: PanelContainer
var _portrait_slot: Control
var _speaker: Label
var _text: Label
var _was_paused := false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := UiKit.dimmer(0.35)
	dim.gui_input.connect(_on_tap)
	add_child(dim)
	_panel = UiKit.panel(Color(0.1, 0.07, 0.08, 0.95), 20, 22)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 18
	_panel.offset_right = -18
	_panel.offset_top = -420
	_panel.offset_bottom = -40
	_panel.gui_input.connect(_on_tap)
	add_child(_panel)
	var col := UiKit.vbox(12)
	_panel.add_child(col)
	var head := UiKit.hbox(14)
	col.add_child(head)
	_portrait_slot = Control.new()
	_portrait_slot.custom_minimum_size = Vector2(84, 84)
	head.add_child(_portrait_slot)
	_speaker = UiKit.label("", 28, UiKit.ACCENT)
	_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_speaker)
	var skip := UiKit.button("Skip", UiKit.PANEL_LIGHT, 20, 96)
	skip.pressed.connect(_finish)
	head.add_child(skip)
	_text = UiKit.body("", roundi(26.0 * subtitle_scale()))
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_text)
	col.add_child(UiKit.label("Tap to continue", 18, UiKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))


## Text scale from settings.subtitle_size: small 0.85, normal 1.0, large 1.25.
static func subtitle_scale() -> float:
	match str(SaveGame.setting("subtitle_size", "normal")):
		"small":
			return 0.85
		"large":
			return 1.25
	return 1.0


## Plays a list of {speaker, text} lines (e.g. Db.dialogue()["pre_boss"]). Pauses the tree
## while open and restores the previous pause state. Await `finished`. Tap, click, or
## ui_accept advances; Skip ends it. An empty list just emits `finished`.
func play(lines: Array) -> void:
	_lines = lines
	_i = 0
	if _lines.is_empty():
		finished.emit.call_deferred()
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	add_to_group(OPEN_GROUP)
	visible = true
	_show()


## Plays the dialogue entry `id` of data/dialogue.json (see Db.dialogue()).
func play_id(id: String) -> void:
	var v: Variant = Db.dialogue().get(id, [])
	play(v if v is Array else [])


## Builds a DialogueBox under `parent`, plays `lines`, frees it afterwards. Awaitable:
## `await DialogueBox.show_lines(self, lines)`.
static func show_lines(parent: Node, lines: Array) -> void:
	var box := DialogueBox.new()
	parent.add_child(box)
	box.play(lines)
	await box.finished
	box.queue_free()


func _show() -> void:
	var line: Dictionary = _lines[_i]
	for c in _portrait_slot.get_children():
		c.queue_free()
	_portrait_slot.add_child(UiKit.portrait(str(line.get("portrait", line.get("speaker", ""))), 84))
	_speaker.text = str(line.get("speaker", ""))
	_text.text = str(line.get("text", ""))
	_text.visible_ratio = 0.0
	var tw := create_tween()
	tw.tween_property(_text, "visible_ratio", 1.0, clampf(_text.text.length() / 70.0, 0.25, 1.2))
	Audio.sfx("page")


func _on_tap(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not tap:
		return
	if _text.visible_ratio < 1.0:
		_text.visible_ratio = 1.0
		return
	_i += 1
	if _i >= _lines.size():
		_finish()
	else:
		_show()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		var fake := InputEventMouseButton.new()
		fake.pressed = true
		fake.button_index = MOUSE_BUTTON_LEFT
		_on_tap(fake)
		get_viewport().set_input_as_handled()


## Ends the dialogue now (the Skip button).
func skip() -> void:
	_finish()


func _finish() -> void:
	if not visible:
		return
	visible = false
	remove_from_group(OPEN_GROUP)
	get_tree().paused = _was_paused
	finished.emit()
