class_name TaoPanel
extends VBoxContainer
## Misteryosong Tao's cart (lobby panel): his fixed upgrades (one-time, per hero or shared),
## charms and consumables, each with its cost and a Buy button that is disabled unless the
## wallet covers the whole cost. Every buy is persisted; `changed` tells the lobby.

signal changed

var save: SaveGame
var _wallet: Label
var _body: VBoxContainer


func setup(p_save: SaveGame) -> void:
	save = p_save
	add_theme_constant_override("separation", 10)
	_wallet = UiKit.label("", 22, UiKit.ACCENT)
	add_child(_wallet)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = UiKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_rebuild()


func buy_upgrade(id: String) -> bool:
	return _after(Upgrades.buy(save, id))


func buy_charm(id: String) -> bool:
	return _after(Charms.buy(save, id))


func buy_consumable(id: String) -> bool:
	return _after(Consumables.buy(save, id, 1))


func _after(ok: bool) -> bool:
	if ok:
		Audio.sfx("coin")
		Game.persist()
		_rebuild()
		changed.emit()
	return ok


func _rebuild() -> void:
	var idx := UiKit.focus_index(_body)
	_wallet.text = wallet_text(save)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_body.add_child(UiKit.label("Upgrades", 26, UiKit.ACCENT))
	for e in Upgrades.stock(save, Upgrades.open_world(save)):
		var d: Dictionary = e
		var id := str(d.get("id", ""))
		var who := str(d.get("hero", ""))
		var who_name := "Shared" if who == "shared" else str(Db.hero_def(who).get("name", who))
		_add_row("%s  (%s)" % [str(d.get("name", id)), who_name], str(d.get("text", "")),
				d.get("cost", {}), Upgrades.owned(save, id), Upgrades.can_buy(save, id), buy_upgrade.bind(id))
	_body.add_child(UiKit.label("Charms", 26, UiKit.ACCENT))
	for cid in Db.charms():
		var c: Dictionary = Db.charms()[cid]
		_add_row(str(c.get("name", cid)), str(c.get("text", "")), c.get("cost", {}),
				Charms.owned(save, str(cid)), Charms.can_buy(save, str(cid)), buy_charm.bind(str(cid)))
	_body.add_child(UiKit.label("Supplies (carry up to %d)" % Consumables.CARRY_LIMIT, 26, UiKit.ACCENT))
	for e in Consumables.stock():
		var d: Dictionary = e
		var id := str(d.get("id", ""))
		_add_row("%s  x%d" % [str(d.get("name", id)), Consumables.count(save, id)], str(d.get("text", "")),
				d.get("cost", {}), false, Consumables.can_buy(save, id), buy_consumable.bind(id))
	UiKit.restore_focus(_body, idx)


func _add_row(title: String, text: String, cost: Variant, owned: bool, can: bool, on_buy: Callable) -> void:
	var row := UiKit.hbox(12)
	_body.add_child(row)
	var col := UiKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UiKit.label(title, 22, UiKit.MUTED if owned else UiKit.TEXT))
	col.add_child(UiKit.body(text, 17, UiKit.MUTED))
	if owned:
		row.add_child(UiKit.label("Owned", 22, UiKit.OK))
		return
	var b := UiKit.button(cost_text(cost), UiKit.ACCENT if can else UiKit.PANEL_LIGHT, 20, 190)
	b.focus_mode = Control.FOCUS_ALL
	b.disabled = not can
	b.pressed.connect(on_buy)
	row.add_child(b)


## "Gold 120  Wood 3".
static func wallet_text(s: SaveGame) -> String:
	if s == null:
		return ""
	var parts := PackedStringArray(["Gold %d" % s.wallet.gold])
	for m in Wallet.MATERIALS:
		parts.append("%s %d" % [str(m).replace("_", " ").capitalize(), s.wallet.amount(str(m))])
	return "   ".join(parts)


## "120 gold + 3 wood".
static func cost_text(cost: Variant) -> String:
	if not cost is Dictionary or (cost as Dictionary).is_empty():
		return "Free"
	var parts := PackedStringArray()
	for k in cost:
		parts.append("%d %s" % [int(cost[k]), str(k).replace("_", " ")])
	return " + ".join(parts)
