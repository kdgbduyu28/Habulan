class_name EquipmentPanel
extends VBoxContainer
## Equipment (lobby panel), per hero: the quick slots (each cycles through the carried
## consumables), the charm slots (equip / take off owned charms) and the owned upgrades, each
## with what it does. Changes are persisted; `changed` tells the lobby.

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
		var b := MenuKit.tab(str(Db.hero_def(id).get("name", id)), 210, id)
		b.pressed.connect(show_hero.bind(id))
		bar.add_child(b)
		_tabs[id] = b
	_body = MenuKit.scroll_body(self)
	show_hero(hero_id)


func show_hero(id: String) -> void:
	hero_id = id
	for k in _tabs:
		MenuKit.select_tab(_tabs[k], k == id)
	_rebuild()


func initial_focus() -> Control:
	return _tabs[hero_id]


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
	options.append_array(_carried())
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
	_body.add_child(UiKit.label("Quick slots", 26, UiKit.ACCENT))
	for slot in Upgrades.quick_slots(save):
		_quick_row(slot)
	var eq := Charms.equipped(save, hero_id)
	_body.add_child(UiKit.label("Charms  %d / %d worn" % [eq.size(), Charms.slots(save)], 26, UiKit.ACCENT))
	var any := false
	for cid in Db.charms():
		if not Charms.owned(save, str(cid)):
			continue
		any = true
		var c: Dictionary = Db.charms()[cid]
		var on := eq.has(str(cid))
		var row := MenuKit.row(_body, on)
		row.add_child(UiKit.icon_rect("shield", 40))
		var col := MenuKit.text_col(row)
		col.add_child(UiKit.label(str(c.get("name", cid)), 22, UiKit.ACCENT if on else UiKit.TEXT))
		col.add_child(UiKit.body(str(c.get("text", "")), 17, UiKit.MUTED))
		var b := UiKit.button("Take off" if on else "Equip", UiKit.PANEL if on else UiKit.ACCENT, 20, 150)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(toggle_charm.bind(str(cid)))
		row.add_child(b)
	if not any:
		_body.add_child(UiKit.body("No charms yet: Tao sells them.", 18, UiKit.MUTED))
	_body.add_child(UiKit.label("Upgrades", 26, UiKit.ACCENT))
	any = false
	for e in Db.upgrades():
		var d: Dictionary = e
		if not Upgrades.owned(save, str(d.get("id", ""))) or not Upgrades.applies_to(d, hero_id):
			continue
		any = true
		var row := MenuKit.row(_body)
		row.add_child(UiKit.icon_rect("check", 32))
		var col := MenuKit.text_col(row)
		col.add_child(UiKit.label(str(d.get("name", "")), 22))
		col.add_child(UiKit.body(str(d.get("text", "")), 17, UiKit.MUTED))
	if not any:
		_body.add_child(UiKit.body("None yet: visit Tao.", 18, UiKit.MUTED))
	UiKit.restore_focus(_body, idx)


func _quick_row(slot: int) -> void:
	var id := quick_item(slot)
	var row := MenuKit.row(_body, id != "")
	row.add_child(UiKit.icon_rect("use", 40))
	var col := MenuKit.text_col(row)
	var what := "Slot %d: empty" % (slot + 1)
	var text := "Buy supplies from Tao, then put one here to use it in a level."
	if id != "":
		what = "%s  x%d" % [str(Consumables.def(id).get("name", id)), Consumables.count(save, id)]
		text = str(Consumables.def(id).get("text", ""))
	elif not _carried().is_empty():
		text = "Press Change to put one of your supplies here."
	col.add_child(UiKit.label(what, 22))
	var note := UiKit.body(text, 17, UiKit.MUTED)
	note.name = "What"
	col.add_child(note)
	var b := UiKit.button("Change", UiKit.PANEL, 20, 150)
	b.focus_mode = Control.FOCUS_ALL
	b.disabled = id == "" and _carried().is_empty()
	b.pressed.connect(cycle_quick.bind(slot))
	row.add_child(b)


## Ids of the consumables carried right now, in shop order.
func _carried() -> Array[String]:
	var out: Array[String] = []
	for e in Consumables.stock():
		var id := str((e as Dictionary).get("id", ""))
		if Consumables.count(save, id) > 0:
			out.append(id)
	return out
