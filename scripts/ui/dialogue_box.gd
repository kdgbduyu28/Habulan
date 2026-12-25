class_name DialogueBox
extends CanvasLayer
## Dialogue player for a simple list of {speaker, text} lines: the speaker's picture and brush name
## tag over a low torn-paper panel, with the player's hero listening, dimmed, on the right.
## Tap / ui_accept to advance, Skip to finish. Pauses the game while open (works paused).

signal finished

## Group of every dialogue that is on screen (StageFlow won't open the pause menu over one).
const OPEN_GROUP := "dialogue_open"
const HEIGHT := 206.0
const PORTRAIT := 290.0
const LISTENER := 190.0
## Brush colour of each speaker's name tag (heroes: UiKit.HERO_BRUSH).
const TAGS := {"tao": "blue", "lola_ines": "pink", "mang_tonyo": "green", "aling_rosa": "red",
		"aswang": "red", "kisap": "blue", "tanglaw": "green", "apo_nuno": "gold", "mang_pukpok": "red",
		"aling_luya": "pink", "lolo_butil": "blue", "tingting": "green", "duwende_king": "red"}

var _lines: Array = []
var _i := 0
var _panel: PanelContainer
var _portrait_slot: TextureRect
var _listener: TextureRect
var _tag_slot: Control
var _count: Label
var _arrow: Polygon2D
var _shown := ""
var _t := 0.0
var _text: Label
var _was_paused := false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := UiKit.dimmer(0.25)
	dim.gui_input.connect(_on_tap)
	add_child(dim)
	_listener = _bottom_art(1.0)
	_listener.name = "Listener"
	_listener.flip_h = true
	_listener.modulate = Color(0.42, 0.36, 0.42)
	add_child(_listener)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	var edge := UiKit.brush("panel")
	edge.texture_margin_left = 0.0
	edge.texture_margin_right = 0.0
	edge.texture_margin_top = 60.0
	edge.content_margin_left = PORTRAIT + 46.0
	edge.content_margin_right = 34.0
	edge.content_margin_top = 58.0
	edge.content_margin_bottom = 14.0
	_panel.add_theme_stylebox_override("panel", edge)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -HEIGHT
	_panel.gui_input.connect(_on_tap)
	add_child(_panel)
	var col := UiKit.vbox(4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)
	_text = UiKit.body("", roundi(28.0 * subtitle_scale()))
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_text)
	var foot := UiKit.hbox(12)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)
	_count = UiKit.label("", 20, UiKit.MUTED)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_count)
	foot.add_child(UiKit.label("Tap to continue", 20, UiKit.MUTED))
	# Drawn, not typed: the font has no arrow, and browsers have no fallback font.
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(0, 7), Vector2(18, 7), Vector2(9, 21)])
	_arrow.color = UiKit.ACCENT
	var arrow_slot := Control.new()
	arrow_slot.custom_minimum_size = Vector2(18, 24)
	arrow_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_slot.add_child(_arrow)
	foot.add_child(arrow_slot)
	_portrait_slot = _bottom_art(0.0)
	_portrait_slot.name = "Speaker"
	add_child(_portrait_slot)
	_tag_slot = Control.new()
	_tag_slot.anchor_top = 1.0
	_tag_slot.anchor_bottom = 1.0
	_tag_slot.offset_left = PORTRAIT + 24.0
	_tag_slot.offset_top = -HEIGHT - 30.0
	_tag_slot.rotation_degrees = -2.0
	_tag_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tag_slot)
	var skip_button := UiKit.button("Skip", UiKit.PANEL_LIGHT, 20, 110)
	skip_button.anchor_left = 1.0
	skip_button.anchor_right = 1.0
	skip_button.offset_left = -134.0
	skip_button.offset_right = -24.0
	skip_button.offset_top = 22.0
	skip_button.offset_bottom = 22.0 + UiKit.TOUCH
	skip_button.pressed.connect(_finish)
	add_child(skip_button)


## A character picture standing on the bottom edge, at the left (0) or right (1).
static func _bottom_art(side: float) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = side
	r.anchor_right = side
	r.anchor_top = 1.0
	r.anchor_bottom = 1.0
	if side == 0.0:
		r.offset_left = 14.0
		r.offset_right = 14.0 + PORTRAIT
		r.offset_top = -PORTRAIT - 6.0
		r.offset_bottom = -6.0
	else:
		r.offset_left = -LISTENER - 24.0
		r.offset_right = -24.0
		r.offset_top = -HEIGHT - LISTENER + 26.0
		r.offset_bottom = -HEIGHT + 26.0
	return r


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
	var who := portrait_id(line)
	var fresh := who != _shown
	_shown = who
	_portrait_slot.texture = UiKit.portrait_texture(who)
	var hero := _listener_id()
	_listener.texture = UiKit.portrait_texture(hero) if hero != who else null
	_listener.flip_h = hero != "teks"  # his cap has his name on it
	for c in _tag_slot.get_children():
		_tag_slot.remove_child(c)
		c.queue_free()
	var style := str(TAGS.get(who, WorldPacks.dict("speaker_tags").get(who, UiKit.HERO_BRUSH.get(who, "gold"))))
	_tag_slot.add_child(UiKit.brush_label(str(line.get("speaker", "")).to_upper(), 34, style))
	_count.text = "%d / %d" % [_i + 1, _lines.size()]
	_text.text = str(line.get("text", ""))
	_text.visible_ratio = 0.0
	var tw := create_tween()
	tw.tween_property(_text, "visible_ratio", 1.0, clampf(_text.text.length() / 70.0, 0.25, 1.2))
	if fresh:
		_portrait_slot.offset_left = -26.0
		_portrait_slot.modulate.a = 0.0
		var inn := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		inn.tween_property(_portrait_slot, "offset_left", 14.0, 0.28)
		inn.tween_property(_portrait_slot, "modulate:a", 1.0, 0.15)
	Audio.sfx("page")


## The character id a line belongs to: its `portrait`, else its speaker's name in snake case.
static func portrait_id(line: Dictionary) -> String:
	return str(line.get("portrait", str(line.get("speaker", "")).to_lower().replace(" ", "_")))


func _listener_id() -> String:
	var g := get_node_or_null("/root/Game")
	return str(g.get("selected_hero")) if g != null else "totoy"


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_arrow.modulate.a = (0.55 + 0.45 * sin(_t * 6.0)) if _text.visible_ratio >= 1.0 else 0.0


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
