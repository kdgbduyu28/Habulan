class_name PanelFrame
extends Control
## A modal panel over the lobby: dimmer, titled frame, Close button. Esc / Back closes the
## top frame (the lobby does that). `content` fills the body and may provide:
##   initial_focus() -> Control   what the keyboard / pad starts on instead of Close
##   frame_size() -> Vector2      its own size instead of the opener's

signal closed

var close_button: Button
var _content: Control


## `viewport` is the visible area (the panel never exceeds it). content is a Control.
static func make(title: String, content: Control, viewport: Vector2,
		width := 1000.0, height := 600.0) -> PanelFrame:
	var f := PanelFrame.new()
	f._content = content
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(UiKit.dimmer(0.65))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(center)
	var want := Vector2(width, height)
	if content.has_method("frame_size"):
		want = content.call("frame_size")
	var panel := UiKit.panel(UiKit.PANEL, 20, 18)
	panel.custom_minimum_size = want.min(viewport - Vector2(32.0, 32.0))
	center.add_child(panel)
	var col := UiKit.vbox(10)
	panel.add_child(col)
	var head := UiKit.hbox(12)
	col.add_child(head)
	head.add_child(UiKit.brush_label(title, 30, "red"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	f.close_button = UiKit.button("Close", UiKit.PANEL_LIGHT, 22, 120)
	f.close_button.focus_mode = Control.FOCUS_ALL
	f.close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.close_button.pressed.connect(f.close)
	head.add_child(f.close_button)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(content)
	return f


func _ready() -> void:
	if is_instance_valid(_content) and _content.has_method("initial_focus"):
		# Twice deferred: whoever opened the frame defers a grab for Close right after adding it.
		(func() -> void: _focus_content.call_deferred()).call_deferred()


func _focus_content() -> void:
	if not is_inside_tree() or not is_instance_valid(_content) or is_queued_for_deletion():
		return
	var c := _content.call("initial_focus") as Control
	if c != null and c.is_visible_in_tree():
		c.grab_focus()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()
