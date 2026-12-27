class_name FoesPanel
extends VBoxContainer
## Who to fight in the practice yard: every enemy met so far (no bosses, no nests), one or three at
## a time. It lies over the paused yard, so Esc, B and Android's Back close it here.

signal picked(kind: String, count: int)
signal closed

## Kind -> its [one, three] buttons.
var buttons: Dictionary = {}
var send_away: Button = null


func setup(kinds: PackedStringArray, someone_there: bool) -> void:
	add_theme_constant_override("separation", 10)
	var bar := UiKit.hbox(14)
	add_child(bar)
	var note := UiKit.body("Beat an enemy in a level and you can call it here.", 20, UiKit.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(note)
	if someone_there:
		send_away = UiKit.button("Send away", UiKit.PANEL_LIGHT, 20, 160)
		send_away.focus_mode = Control.FOCUS_ALL
		send_away.pressed.connect(func() -> void: picked.emit("", 0))
		bar.add_child(send_away)
	var body := MenuKit.scroll_body(self)
	for kind in kinds:
		var row := MenuKit.row(body)
		row.add_child(MenuKit.face(kind, 64))
		var col := MenuKit.text_col(row)
		col.add_child(UiKit.label(str(Db.enemy(kind).get("name", kind)), 24))
		var pair: Array[Button] = []
		for n: int in [1, 3]:
			var b := UiKit.button("Fight one" if n == 1 else "Three", UiKit.ACCENT if n == 1 else UiKit.PANEL_LIGHT, 20, 130)
			b.focus_mode = Control.FOCUS_ALL
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func() -> void: picked.emit(kind, n))
			row.add_child(b)
			pair.append(b)
		buttons[kind] = pair


func initial_focus() -> Control:
	return (buttons.values()[0] as Array)[0] if not buttons.is_empty() else null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		closed.emit()
