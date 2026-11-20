class_name InspectCard
extends CanvasLayer
## "Can I take this on yet?" Dungeon details, readiness per hero, enemy/boss silhouettes
## until met, reward tier, this hero's record, hero picker, Enter / Back.

signal closed
signal enter(dungeon_id: String, class_id: String)

var dungeon_id := ""
var dungeon: Dictionary
var selected := ""
var _body: VBoxContainer
var _record: Label
var _enter: Button
var _picker: HBoxContainer


func open(id: String) -> void:
	dungeon_id = id
	dungeon = Db.dungeon(id)
	selected = Game.save.active_hero
	layer = 35
	add_child(UiKit.dimmer(0.6))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + k, 18)
	margin.add_theme_constant_override("margin_top", 110)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	var panel := UiKit.panel()
	margin.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_body = UiKit.vbox(14)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_build()


func _build() -> void:
	var sealed := bool(dungeon.get("sealed", false))
	_body.add_child(UiKit.label(dungeon.get("name", ""), 36, UiKit.ACCENT))
	_body.add_child(UiKit.label(dungeon.get("subtitle", ""), 22, UiKit.MUTED))
	var rooms: int = dungeon.get("rooms", []).size()
	var facts := "Recommended level %d" % int(dungeon.recommended_level)
	if rooms > 0:
		facts += "  ·  %d rooms + boss" % rooms
	_body.add_child(UiKit.label(facts, 22))
	if sealed:
		_body.add_child(UiKit.body("Sealed. The old seals still hold... for now.", 22, Color("#ffb3a8")))

	_section("Your heroes")
	_picker = UiKit.hbox(10)
	_body.add_child(_picker)
	for c in Roster.CLASS_IDS:
		_picker.add_child(_hero_chip(c))

	_section("Enemies")
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_body.add_child(flow)
	for e in Db.dungeon_enemy_ids(dungeon_id):
		var met := bool(Game.save.bestiary.get(e, false))
		flow.add_child(_chip(Db.enemy(e).get("name", e) if met else "???", UiKit.TEXT if met else UiKit.MUTED))
	var boss: String = dungeon.get("boss", "")
	var beaten := bool(Game.save.bosses_beaten.get(boss, false))
	_section("Boss")
	_body.add_child(_chip(Db.enemy(boss).get("name", boss) if beaten else "??? (unknown)", Color("#ffb3a8") if beaten else UiKit.MUTED))

	_section("Rewards")
	var max_r := int(dungeon.get("max_rarity", 1))
	var reward := UiKit.label("Up to %s gear" % Item.RARITY_NAMES[max_r], 22, Item.RARITY_COLORS[max_r])
	_body.add_child(reward)
	var g: Array = dungeon.get("gold", [0, 0])
	_body.add_child(UiKit.label("Gold %d-%d per enemy, more from the boss" % [g[0], g[1]], 20, Color("#ffd86b")))

	_section("Record")
	_record = UiKit.label("", 22)
	_body.add_child(_record)

	var row := UiKit.hbox(12)
	_body.add_child(row)
	var back := UiKit.button("Back", UiKit.PANEL_LIGHT, 26)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(close)
	row.add_child(back)
	_enter = UiKit.button("Enter", UiKit.ACCENT, 28)
	_enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter.disabled = sealed
	_enter.pressed.connect(func(): enter.emit(dungeon_id, selected))
	row.add_child(_enter)
	_refresh()


func _section(title: String) -> void:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 6)
	_body.add_child(sep)
	_body.add_child(UiKit.label(title, 20, UiKit.MUTED))


func _chip(text: String, color: Color) -> Control:
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 10, 10)
	p.add_child(UiKit.label(text, 20, color))
	return p


func _hero_chip(class_id: String) -> Control:
	var h := Game.save.roster.hero(class_id)
	var b := Button.new()
	b.name = class_id
	b.custom_minimum_size = Vector2(0, 120)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.pressed.connect(func():
		selected = class_id
		_refresh())
	var col := UiKit.vbox(4)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var name_l := UiKit.label(h.display_name(), 20, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name_l)
	var r := Readiness.of(h.level, int(dungeon.recommended_level))
	var lv := UiKit.label("Lv %d" % h.level, 22, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(lv)
	var ready_l := UiKit.label(Readiness.LABELS[r], 20, Readiness.COLORS[r], HORIZONTAL_ALIGNMENT_CENTER)
	ready_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(ready_l)
	return b


func _refresh() -> void:
	for c in _picker.get_children():
		var b := c as Button
		var on := String(b.name) == selected
		b.button_pressed = on
		var col := Db.hex_color(Db.class_def(String(b.name)).get("portrait_color", "#555555"))
		var style := UiKit.box(col.darkened(0.15) if on else UiKit.PANEL_LIGHT, 14, 3 if on else 0, Color.WHITE, 8)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, style)
	var h := Game.save.roster.hero(selected)
	var rec: Dictionary = h.clears.get(dungeon_id, {})
	if rec.is_empty():
		_record.text = "%s hasn't cleared this yet." % h.display_name()
	else:
		_record.text = "%s: cleared x%d · best %s" % [h.display_name(), int(rec.count),
			ResultScreen._time(float(rec.best_time))]
	var r := Readiness.of(h.level, int(dungeon.recommended_level))
	if _enter != null and not bool(dungeon.get("sealed", false)):
		_enter.text = "Enter as %s" % h.display_name() if r != Readiness.RED else "Enter anyway (%s)" % h.display_name()


func close() -> void:
	closed.emit()
	queue_free()
