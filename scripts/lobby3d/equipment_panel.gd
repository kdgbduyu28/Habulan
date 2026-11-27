class_name EquipmentPanel
extends VBoxContainer
## Equipment (lobby panel), per hero: the owned upgrades, the charm slots (equip / take off
## owned charms) and the quick slots (each cycles through the carried consumables). Changes are
## persisted; `changed` tells the lobby.

signal changed

var save: SaveGame
var hero_id := "totoy"
var _tabs: Dictionary = {}
var _body: VBoxContainer


func setup(p_save: SaveGame, p_hero: String) -> void:
	save = p_save
	hero_id = p_hero if Db.HERO_IDS.has(p_hero) else "totoy"
	add_theme_constant_override("separation", 10)
	var bar := UiKit.hbox(10)
	add_child(bar)
	for id in Db.HERO_IDS:
		var b := UiKit.button(str(Db.hero_def(id).get("name", id)), UiKit.PANEL_LIGHT, 20, 170)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(show_hero.bind(id))
		bar.add_child(b)
		_tabs[id] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = UiKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	show_hero(hero_id)


func show_hero(id: String) -> void:
	hero_id = id
	for k in _tabs:
		(_tabs[k] as Button).modulate = Color.WHITE if k == id else Color(1, 1, 1, 0.5)
	_rebuild()


## Equips an owned charm on the shown hero (the oldest comes off when full), or takes it off.
func toggle_charm(id: String) -> void:
	if Charms.equipped(save, hero_id).has(id):
		Charms.unequip(save, hero_id, id)
	else:
		Charms.equip(save, hero_id, id)
	_changed()


## Puts the next carried consumable (or nothing) in quick slot `slot`.
func cycle_quick(slot: int) -> void:
	var options: Array[String] = [""]
	for e in Consumables.stock():
		var id := str((e as Dictionary).get("id", ""))
		if Consumables.count(save, id) > 0:
			options.append(id)
	var cur := quick_item(slot)
	var i := options.find(cur)
	Consumables.assign_quick(save, hero_id, slot, options[(i + 1) % options.size()])
	_changed()


func quick_item(slot: int) -> String:
	var list: Variant = save.quick.get(hero_id, [])
	if list is Array and slot < (list as Array).size():
		return str((list as Array)[slot])
	return ""


func _changed() -> void:
	Game.persist()
	_rebuild()
	changed.emit()


func _rebuild() -> void:
	var idx := UiKit.focus_index(_body)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var owned := HeroCard.owned_upgrade_names(save, hero_id)
	_body.add_child(UiKit.label("Upgrades", 26, UiKit.ACCENT))
	_body.add_child(UiKit.body(", ".join(owned) if not owned.is_empty() else "None yet: visit Tao.", 18, UiKit.MUTED))
	var eq := Charms.equipped(save, hero_id)
	_body.add_child(UiKit.label("Charms (%d / %d slots)" % [eq.size(), Charms.slots(save)], 26, UiKit.ACCENT))
	var any := false
	for cid in Db.charms():
		if not Charms.owned(save, str(cid)):
			continue
		any = true
		var c: Dictionary = Db.charms()[cid]
		var on := eq.has(str(cid))
		var row := UiKit.hbox(12)
		_body.add_child(row)
		var col := UiKit.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UiKit.label(str(c.get("name", cid)), 22, UiKit.OK if on else UiKit.TEXT))
		col.add_child(UiKit.body(str(c.get("text", "")), 17, UiKit.MUTED))
		var b := UiKit.button("Take off" if on else "Equip", UiKit.PANEL_LIGHT if on else UiKit.ACCENT, 20, 150)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(toggle_charm.bind(str(cid)))
		row.add_child(b)
	if not any:
		_body.add_child(UiKit.body("No charms yet: Tao sells them.", 18, UiKit.MUTED))
	_body.add_child(UiKit.label("Quick slots", 26, UiKit.ACCENT))
	for slot in Upgrades.quick_slots(save):
		var id := quick_item(slot)
		var row := UiKit.hbox(12)
		_body.add_child(row)
		var what := "Empty"
		if id != "":
			what = "%s  x%d" % [str(Consumables.def(id).get("name", id)), Consumables.count(save, id)]
		var l := UiKit.label("Slot %d: %s" % [slot + 1, what], 22)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := UiKit.button("Change", UiKit.PANEL_LIGHT, 20, 150)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(cycle_quick.bind(slot))
		row.add_child(b)
	UiKit.restore_focus(_body, idx)
