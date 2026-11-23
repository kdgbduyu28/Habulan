class_name ItemCard
extends PanelContainer
## Details of one piece of gear: rarity-coloured name, slot, level, base and affix lines,
## and the actions that make sense for it (equip / unequip / sell).

signal equip_pressed(uid: String)
signal unequip_pressed(uid: String)
signal sell_pressed(uid: String)


## Shows `item` for the hero `hero_id`. null shows a hint.
func show_item(item: Item, hero_id: String, save: SaveGame) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var col := item.color() if item != null else UiKit.MUTED
	add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_LIGHT, 14, 3, col.darkened(0.2), 14))
	var v := UiKit.vbox(6)
	add_child(v)
	if item == null:
		v.add_child(UiKit.body("Pick a piece of gear to see its stats.", 20, UiKit.MUTED))
		return
	var title := UiKit.label(item.display_name(), 26, col)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	v.add_child(UiKit.label("%s  -  %s  -  Lv. %d" % [Item.RARITY_NAMES[item.rarity],
			LobbyMath.SLOT_NAMES.get(item.slot(), item.slot()), item.item_level], 18, UiKit.MUTED))
	for line in item.base_lines():
		v.add_child(UiKit.label(str(line), 22, UiKit.TEXT))
	for line in item.affix_lines():
		v.add_child(UiKit.label(str(line), 20, UiKit.OK))
	var wearer := save.roster.wearer_of(item.uid)
	if wearer != "" and wearer != hero_id:
		v.add_child(UiKit.body("Worn by %s." % Db.hero_def(wearer).get("name", wearer), 18, UiKit.MUTED))
	if not item.can_equip(hero_id):
		v.add_child(UiKit.body("Not for %s." % Db.hero_def(hero_id).get("name", hero_id), 18, UiKit.DANGER))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	var row := UiKit.hbox(8)
	v.add_child(row)
	if wearer == hero_id:
		var un := UiKit.button("Unequip", UiKit.PANEL, 22)
		un.focus_mode = Control.FOCUS_ALL
		un.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		un.pressed.connect(func(): unequip_pressed.emit(item.uid))
		row.add_child(un)
	else:
		var eq := UiKit.button("Equip", UiKit.ACCENT, 22)
		eq.focus_mode = Control.FOCUS_ALL
		eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq.disabled = not item.can_equip(hero_id)
		eq.pressed.connect(func(): equip_pressed.emit(item.uid))
		row.add_child(eq)
	var sell := UiKit.button("Sell %d" % Shop.sell_price(item), UiKit.DANGER.darkened(0.2), 22)
	sell.focus_mode = Control.FOCUS_ALL
	sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell.disabled = wearer != ""
	sell.pressed.connect(func(): sell_pressed.emit(item.uid))
	row.add_child(sell)
