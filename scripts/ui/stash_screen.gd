class_name StashScreen
extends CanvasLayer
## The shared bag: a tab per hero with their 3 slots and stats, the 60-slot grid, and an
## item detail panel with Equip / Unequip and a stat-change preview.

signal closed

var class_id := ""
var _tabs: HBoxContainer
var _slots: VBoxContainer
var _stats: Label
var _grid: GridContainer
var _detail: VBoxContainer
var _count: Label
var _selected := ""


func open(p_class: String) -> void:
	class_id = p_class
	layer = 35
	add_child(UiKit.dimmer(0.7))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + k, 14)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var panel := UiKit.panel(UiKit.PANEL, 18, 14)
	margin.add_child(panel)
	var col := UiKit.vbox(10)
	panel.add_child(col)
	var head := UiKit.hbox(10)
	col.add_child(head)
	var title := UiKit.label("Bag", 34, UiKit.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count = UiKit.label("", 20, UiKit.MUTED)
	head.add_child(_count)
	var close_b := UiKit.button("Close", UiKit.PANEL_LIGHT, 22, 110)
	close_b.pressed.connect(func():
		Game.persist()
		closed.emit()
		queue_free())
	head.add_child(close_b)
	_tabs = UiKit.hbox(8)
	col.add_child(_tabs)
	var top := UiKit.hbox(12)
	col.add_child(top)
	_slots = UiKit.vbox(6)
	_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_slots)
	_stats = UiKit.label("", 18, UiKit.TEXT)
	_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_stats)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)
	_detail = UiKit.vbox(8)
	col.add_child(_detail)
	_refresh()


func _refresh() -> void:
	for n in [_tabs, _slots, _grid, _detail]:
		for c in n.get_children():
			c.queue_free()
	for c in Roster.CLASS_IDS:
		var def := Db.class_def(c)
		var col := Db.hex_color(def.get("portrait_color", "#555555"))
		var b := UiKit.button(def.name, col if c == class_id else UiKit.PANEL_LIGHT, 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			class_id = c
			_selected = ""
			_refresh())
		_tabs.add_child(b)
	var stash := Game.save.stash
	var hero := Game.save.roster.hero(class_id)
	for slot in HeroState.SLOTS:
		var uid: String = hero.equipped[slot]
		var it := stash.get_item(uid)
		var text := "%s: %s" % [slot.capitalize(), it.display_name() if it != null else "-"]
		var b := UiKit.button(text, UiKit.PANEL_LIGHT, 18)
		if it != null:
			b.add_theme_color_override("font_color", it.color())
			b.pressed.connect(_select.bind(uid))
		_slots.add_child(b)
	var st := HeroStats.compute(hero, stash)
	_stats.text = "Lv %d %s\nHP %d\nPower %d\nDefence %d\nCrit %d%%\nAtk speed +%d%%\nCDR %d%%" % [
		hero.level, hero.display_name(), roundi(st.max_hp), roundi(st.power), roundi(st.defence),
		roundi(st.crit_chance * 100), roundi(st.attack_speed * 100), roundi(minf(st.cdr, Cooldown.MAX_CDR) * 100)]
	_count.text = "%d / %d" % [stash.size(), Stash.CAPACITY]
	var items := stash.items()
	items.sort_custom(func(a, b): return a.rarity > b.rarity if a.rarity != b.rarity else a.item_level > b.item_level)
	for it in items:
		_grid.add_child(_cell(it))
	for i in Stash.CAPACITY - items.size():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(118, 76)
		empty.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0.25), 10))
		_grid.add_child(empty)
	if _selected != "":
		_show_detail(stash.get_item(_selected))


func _cell(it: Item) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(118, 76)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.text = "%s\nLv %d" % [it.display_name(), it.item_level]
	b.add_theme_font_size_override("font_size", 15)
	if UiKit.font() != null:
		b.add_theme_font_override("font", UiKit.font())
	b.add_theme_color_override("font_color", it.color())
	var wearer := Game.save.roster.wearer_of(it.uid)
	var border := 4 if it.uid == _selected else 2
	var bg := UiKit.PANEL_LIGHT.lightened(0.08) if wearer != "" else UiKit.PANEL_LIGHT
	b.add_theme_stylebox_override("normal", UiKit.box(bg, 10, border, it.color(), 4))
	b.add_theme_stylebox_override("hover", UiKit.box(bg.lightened(0.05), 10, border, it.color(), 4))
	b.add_theme_stylebox_override("pressed", UiKit.box(bg.darkened(0.1), 10, border, it.color(), 4))
	b.pressed.connect(_select.bind(it.uid))
	return b


func _select(uid: String) -> void:
	_selected = uid
	_refresh()


func _show_detail(it: Item) -> void:
	if it == null:
		return
	var box := UiKit.panel(Color(0.12, 0.08, 0.09), 14, 12)
	_detail.add_child(box)
	var col := UiKit.vbox(6)
	box.add_child(col)
	col.add_child(UiKit.label("%s - %s %s" % [it.display_name(), Item.RARITY_NAMES[it.rarity], it.slot()],
		22, it.color()))
	var lines: Array = it.base_lines() + it.affix_lines()
	col.add_child(UiKit.label("Item level %d · %s" % [it.item_level, " · ".join(PackedStringArray(lines))], 18))
	if it.legendary_text() != "":
		col.add_child(UiKit.body(it.legendary_text(), 18, Item.RARITY_COLORS[3]))
	var names: Array = []
	for c in it.allowed_classes():
		names.append(Db.class_def(c).name)
	var wearer := Game.save.roster.wearer_of(it.uid)
	col.add_child(UiKit.label("For: %s%s" % [", ".join(PackedStringArray(names)),
		("  ·  worn by " + Db.class_def(wearer).name) if wearer != "" else ""], 18, UiKit.MUTED))
	var hero := Game.save.roster.hero(class_id)
	if it.can_equip(class_id):
		col.add_child(UiKit.label(_delta_text(hero, it), 18, UiKit.OK))
	var row := UiKit.hbox(10)
	col.add_child(row)
	if wearer == class_id:
		var un := UiKit.button("Unequip", UiKit.PANEL_LIGHT, 20)
		un.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		un.pressed.connect(func():
			Game.save.roster.unequip(class_id, it.slot())
			Game.persist()
			_refresh())
		row.add_child(un)
	elif it.can_equip(class_id):
		var eq := UiKit.button("Equip on %s" % hero.display_name(), UiKit.ACCENT, 20)
		eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq.pressed.connect(func():
			Game.save.roster.equip(class_id, it.uid, Game.save.stash)
			Audio.sfx("pickup")
			Game.persist()
			_refresh())
		row.add_child(eq)
	else:
		row.add_child(UiKit.label("%s can't use this." % hero.display_name(), 18, UiKit.DANGER))


## "Power +3 · Defence -1" if this item replaced what's in its slot now.
func _delta_text(hero: HeroState, it: Item) -> String:
	var stash := Game.save.stash
	var before := HeroStats.compute(hero, stash)
	var copy := HeroState.from_dict(hero.to_dict())
	copy.equipped[it.slot()] = it.uid
	var after := HeroStats.compute(copy, stash)
	var parts: Array = []
	for k in [["max_hp", "HP"], ["power", "Power"], ["defence", "Defence"]]:
		var d: float = after.get(k[0]) - before.get(k[0])
		if absf(d) >= 0.5:
			parts.append("%s %s%d" % [k[1], "+" if d > 0 else "", roundi(d)])
	return "If equipped: " + (" · ".join(PackedStringArray(parts)) if not parts.is_empty() else "no change to HP/Power/Defence")
