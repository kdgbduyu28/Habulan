class_name Credits
extends CanvasLayer
## The credits: they roll once and close by themselves; any key, click, tap or the Skip button
## closes them sooner. What is listed here is what CREDITS.md lists.

signal closed

const SPEED := 46.0
## Presses this soon after it opens are the last talk's, not a wish to skip.
const DEAF := 0.8
const INK := Color("#140d1e")
const LINES := [
	["title", "HABULAN"],
	["line", "The dark wanted to be the only story."], ["line", "It should have asked around first."],
	["head", "Design, story and code"], ["line", "Made by its creator, one night at a time"],
	["head", "Concept and hero art"], ["line", "The creator of Habulan"],
	["head", "Characters and props"], ["line", "KayKit Adventurers, Halloween Bits"], ["line", "and Dungeon Remastered"], ["line", "by Kay Lousberg (CC0)"],
	["head", "Music"], ["line", "Magician Village and Mysterious Cave Theme"], ["line", "by beardalaxy (CC0)"],
	["head", "Sounds"], ["line", "50 RPG Sound Effects and Interface Sounds"], ["line", "by Kenney (CC0)"], ["line", "Everything else synthesised for the game"],
	["head", "Lettering"], ["line", "Lilita One by Juan Montoreano"], ["line", "(SIL Open Font License 1.1)"],
	["head", "Built with"], ["line", "Godot Engine (MIT)"], ["line", "GUT, for the tests (MIT)"],
	["head", "The stories"], ["line", "belong to everyone who was ever told"], ["line", "to be home before dark"], ["line", "and to every Lola who told them"],
	["title", "Salamat"], ["line", "The fire is still lit. Come back any time."],
]

var _roll: VBoxContainer = null
var _t := 0.0
var _done := false


func _init() -> void:
	name = "Credits"
	layer = 60


func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color(INK, 0.94)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_roll = VBoxContainer.new()
	_roll.add_theme_constant_override("separation", 6)
	back.add_child(_roll)
	for l: Array in LINES:
		var lb := Label.new()
		lb.text = str(l[1])
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if UiKit.font() != null:
			lb.add_theme_font_override("font", UiKit.font())
		var kind := str(l[0])
		lb.add_theme_font_size_override("font_size", {"title": 64, "head": 26, "line": 24}[kind])
		lb.add_theme_color_override("font_color", {"title": Color("#ffd27a"), "head": Color("#c8a2ff"), "line": Color("#f5efe0")}[kind])
		if kind != "line":
			var gap := Control.new()
			gap.custom_minimum_size.y = 34
			_roll.add_child(gap)
		_roll.add_child(lb)
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip"
	skip.focus_mode = Control.FOCUS_NONE
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -150
	skip.offset_top = -76
	skip.offset_right = -24
	skip.offset_bottom = -24
	if UiKit.font() != null:
		skip.add_theme_font_override("font", UiKit.font())
	skip.pressed.connect(close)
	back.add_child(skip)
	_place()


func _place() -> void:
	var size := get_viewport().get_visible_rect().size
	_roll.size.x = size.x
	_roll.position = Vector2(0, size.y * 0.9 - _t * SPEED)


func _process(delta: float) -> void:
	_t += delta
	_place()
	if _roll.position.y + _roll.size.y < 0.0:
		close()


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if _t < DEAF:
		return
	var press := event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton
	if press and event.is_pressed() and not event.is_echo():
		close()


func close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()
