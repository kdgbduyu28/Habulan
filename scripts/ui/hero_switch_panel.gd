class_name HeroSwitchPanel
extends CanvasLayer
## Lolo Kanor's well: pick which roster hero walks the field.

signal chosen(class_id: String)
signal closed


func open(current: String) -> void:
	layer = 35
	add_child(UiKit.dimmer(0.6))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UiKit.panel()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var box := UiKit.vbox(12)
	panel.add_child(box)
	box.add_child(UiKit.label("Rest at the well", 34, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.body("Potions refilled. Who walks the field next?", 22, UiKit.MUTED))
	for c in Roster.CLASS_IDS:
		var h := Game.save.roster.hero(c)
		var def := Db.class_def(c)
		var col := Db.hex_color(def.get("portrait_color", "#555555"))
		var text := "%s - %s · Lv %d%s" % [def.name, def.get("title", ""), h.level, "  (now)" if c == current else ""]
		var b := UiKit.button(text, col if c != current else col.darkened(0.4), 22)
		b.disabled = c == current
		b.pressed.connect(func():
			chosen.emit(c)
			queue_free())
		box.add_child(b)
	var close_b := UiKit.button("Close", UiKit.PANEL_LIGHT, 22)
	close_b.pressed.connect(func():
		closed.emit()
		queue_free())
	box.add_child(close_b)
