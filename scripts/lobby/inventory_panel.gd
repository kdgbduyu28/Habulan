class_name InventoryPanel
extends HBoxContainer
## The active hero's three gear slots, the bag (filtered by slot) and the selected item's card.

signal changed

var _filter := ""        # "" = all slots
var _selected_uid := ""
var _slots_box: VBoxContainer
var _bag_grid: GridContainer
var _bag_count: Label
var _filter_row: HBoxContainer
var _card: ItemCard
var _stat_label: Label


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_slots_box = UiKit.vbox(8)
	_slots_box.custom_minimum_size = Vector2(270, 0)
	add_child(_slots_box)
	var mid := UiKit.vbox(8)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(mid)
	_filter_row = UiKit.hbox(6)
	mid.add_child(_filter_row)
	_bag_count = UiKit.label("", 18, UiKit.MUTED)
	mid.add_child(_bag_count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(scroll)
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 2
	_bag_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_grid.add_theme_constant_override("h_separation", 8)
	_bag_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_bag_grid)
	_card = ItemCard.new()
	_card.custom_minimum_size = Vector2(300, 0)
	_card.equip_pressed.connect(_on_equip)
	_card.unequip_pressed.connect(_on_unequip)
	_card.sell_pressed.connect(_on_sell)
	add_child(_card)
	_refresh()


func _hero() -> String:
	return Game.save.active_hero


func _refresh() -> void:
	var focus_idx := UiKit.focus_index(self)
	var save := Game.save
	var hero := save.roster.hero(_hero())
	for c in _slots_box.get_children():
		_slots_box.remove_child(c)
		c.queue_free()
	_slots_box.add_child(UiKit.label("%s  Lv. %d" % [hero.display_name(), hero.level], 26, LobbyMath.hero_color(_hero()).lightened(0.3)))
	for slot in HeroState.SLOTS:
		_slots_box.add_child(_slot_row(slot, hero))
	var st := Game.stats()
	_stat_label = UiKit.body("HP %d   Power %d\nDefence %d   Crit %d%%" % [
			roundi(st.max_hp), roundi(st.power), roundi(st.defence), roundi(st.crit_chance * 100.0)], 19, UiKit.MUTED)
	_slots_box.add_child(_stat_label)
	_rebuild_filter()
	_rebuild_bag()
	var sel: Item = save.stash.get_item(_selected_uid) if _selected_uid != "" else null
	if sel == null:
		_selected_uid = ""
	_card.show_item(sel, _hero(), save)
	UiKit.restore_focus(self, focus_idx)


func _slot_row(slot: String, hero: HeroState) -> Control:
	var uid: String = hero.equipped.get(slot, "")
	var item: Item = Game.save.stash.get_item(uid) if uid != "" else null
	var b := UiKit.button("", UiKit.PANEL_LIGHT, 20)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 76)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%s\n%s" % [LobbyMath.SLOT_NAMES.get(slot, slot), item.display_name() if item != null else "(empty)"]
	if item != null:
		b.add_theme_color_override("font_color", item.color())
		b.add_theme_color_override("font_hover_color", item.color())
		b.pressed.connect(func(): _select(item.uid))
	else:
		b.add_theme_color_override("font_color", UiKit.MUTED)
		b.pressed.connect(func(): _set_filter(slot))
	return b


func _rebuild_filter() -> void:
	for c in _filter_row.get_children():
		_filter_row.remove_child(c)
		c.queue_free()
	for f in ["", "weapon", "armour", "accessory"]:
		var label: String = "All" if f == "" else str(LobbyMath.SLOT_NAMES[f])
		var b := UiKit.button(label, UiKit.ACCENT if f == _filter else UiKit.PANEL_LIGHT, 18, 0)
		b.focus_mode = Control.FOCUS_ALL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _set_filter(f))
		_filter_row.add_child(b)


func _rebuild_bag() -> void:
	for c in _bag_grid.get_children():
		_bag_grid.remove_child(c)
		c.queue_free()
	var shown := 0
	var items: Array = Game.save.stash.items()
	items.sort_custom(func(a: Item, b: Item) -> bool:
		return a.rarity > b.rarity or (a.rarity == b.rarity and a.item_level > b.item_level))
	for it: Item in items:
		if _filter != "" and it.slot() != _filter:
			continue
		if not it.can_equip(_hero()):
			continue
		shown += 1
		var worn := Game.save.roster.wearer_of(it.uid) != ""
		var b := UiKit.button("%s%s\nLv. %d" % [it.display_name(), "  (worn)" if worn else "", it.item_level],
				UiKit.PANEL_LIGHT if it.uid != _selected_uid else UiKit.PANEL.lightened(0.25), 18)
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(0, 68)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_color", it.color())
		b.add_theme_color_override("font_hover_color", it.color())
		b.pressed.connect(func(): _select(it.uid))
		_bag_grid.add_child(b)
	if shown == 0:
		_bag_grid.add_child(UiKit.body("Nothing here yet. Gear drops from reward chests, quests and Misteryosong Tao.", 20, UiKit.MUTED))
	_bag_count.text = "Bag %d / %d" % [Game.save.stash.size(), Stash.CAPACITY]


func _set_filter(f: String) -> void:
	_filter = f
	_refresh()


func _select(uid: String) -> void:
	_selected_uid = uid
	_refresh()


func _commit() -> void:
	Game.persist()
	changed.emit()
	_refresh()


func _on_equip(uid: String) -> void:
	if Game.save.roster.equip(_hero(), uid, Game.save.stash):
		Audio.sfx("confirm")
		_commit()
	else:
		Audio.sfx("error")


func _on_unequip(uid: String) -> void:
	var item := Game.save.stash.get_item(uid)
	if item != null:
		Game.save.roster.unequip(_hero(), item.slot())
		_commit()


func _on_sell(uid: String) -> void:
	if Shop.sell(Game.save, uid) > 0:
		Audio.sfx("coin")
		_selected_uid = ""
		_commit()
	else:
		Audio.sfx("error")
