class_name ResultScreen
extends CanvasLayer
## End of a run: outcome, time, XP / level-ups, gold, items kept / lost / auto-sold.

signal continued

const TITLES := {"clear": "Dungeon cleared!", "retreat": "You retreated", "death": "You fell..."}
const COLORS := {"clear": Color("#ffd24a"), "retreat": Color("#9fc4ff"), "death": Color("#e0533f")}


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS


func show_result(r: Dictionary) -> void:
	add_child(UiKit.dimmer(0.75))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UiKit.panel()
	panel.custom_minimum_size = Vector2(600, 0)
	center.add_child(panel)
	var box := UiKit.vbox(12)
	panel.add_child(box)
	var outcome: String = r.get("outcome", "retreat")
	box.add_child(UiKit.label(TITLES.get(outcome, outcome), 40, COLORS.get(outcome, UiKit.TEXT),
		HORIZONTAL_ALIGNMENT_CENTER))
	var d := Db.dungeon(r.get("dungeon_id", ""))
	box.add_child(UiKit.label("%s · %s" % [d.get("name", ""), _time(float(r.get("time", 0.0)))], 22,
		UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if r.get("first_clear", false):
		box.add_child(UiKit.label("First clear!", 24, UiKit.OK, HORIZONTAL_ALIGNMENT_CENTER))
	var lv: int = r.get("level_ups", 0)
	box.add_child(UiKit.label("+%d XP%s" % [r.get("xp", 0), ("   ·   Level up! x%d" % lv) if lv > 0 else ""],
		26, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.label("+%d gold" % r.get("gold", 0), 26, Color("#ffd86b"), HORIZONTAL_ALIGNMENT_CENTER))
	_items(box, "Kept", r.get("kept", []))
	if not r.get("lost", []).is_empty():
		_items(box, "Lost (you fell before getting them out)", r.lost)
	if not r.get("auto_sold", []).is_empty():
		_items(box, "Bag full: sold for %d gold" % r.get("auto_sold_gold", 0), r.auto_sold)
	var ok := UiKit.button("Continue", UiKit.ACCENT, 28)
	ok.pressed.connect(func():
		queue_free()
		continued.emit())
	box.add_child(ok)
	if outcome != "clear":
		Audio.sfx("ui_error")
	else:
		Audio.sfx("level_up")


func _items(box: VBoxContainer, title: String, items: Array) -> void:
	if items.is_empty():
		return
	box.add_child(UiKit.label(title, 20, UiKit.MUTED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	box.add_child(flow)
	for it in items:
		var item: Item = it
		var chip := UiKit.panel(UiKit.PANEL_LIGHT, 10, 8)
		chip.add_child(UiKit.label(item.display_name(), 18, item.color()))
		flow.add_child(chip)


static func _time(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]
