class_name PanelFrame
extends Control
## A modal panel over the lobby: dimmer, titled frame, Close button. Esc / Back closes the
## top frame (the lobby does that). `content` fills the body.

signal closed

var close_button: Button


## `viewport` is the visible area (the panel never exceeds it). content is a Control.
static func make(title: String, content: Control, viewport: Vector2,
		width := 1000.0, height := 600.0) -> PanelFrame:
	var f := PanelFrame.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(UiKit.dimmer(0.65))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 16)
	panel.custom_minimum_size = Vector2(minf(width, viewport.x - 32.0), minf(height, viewport.y - 32.0))
	center.add_child(panel)
	var col := UiKit.vbox(10)
	panel.add_child(col)
	var head := UiKit.hbox(12)
	col.add_child(head)
	var t := UiKit.label(title, 34, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	f.close_button = UiKit.button("Close", UiKit.PANEL_LIGHT, 22, 120)
	f.close_button.focus_mode = Control.FOCUS_ALL
	f.close_button.pressed.connect(f.close)
	head.add_child(f.close_button)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(content)
	return f


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()
