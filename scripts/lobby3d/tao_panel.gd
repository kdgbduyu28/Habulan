class_name TaoPanel
extends VBoxContainer
## Misteryosong Tao's cart (lobby panel): his fixed upgrades (one-time, per hero or shared),
## charms and consumables. The tabs filter the upgrades: a hero's tab (the selected hero's at
## first) shows what works for that hero, shared ones included. Each cost part has its icon and
## is red when the wallet is short; under it is why Buy is off. Every buy is persisted;
## `changed` tells the lobby.

signal changed

const FILTERS: PackedStringArray = ["all", "totoy", "nene", "teks", "shared"]

var save: SaveGame
var filter := "all"
var _tabs: Dictionary = {}
var _wallet: HBoxContainer
var _body: VBoxContainer


func setup(p_save: SaveGame) -> void:
	save = p_save
	add_theme_constant_override("separation", 10)
	var bar := UiKit.hbox(8)
	add_child(bar)
	for id in FILTERS:
		var hero := Db.HERO_IDS.has(id)
		var b := MenuKit.tab(_who(id), 110 if hero else 90, id if hero else "")
		b.pressed.connect(show_filter.bind(id))
		bar.add_child(b)
		_tabs[id] = b
	_wallet = UiKit.hbox(16)
	_wallet.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	bar.add_child(_wallet)
	_body = MenuKit.scroll_body(self)
	show_filter(Game.selected_hero if Db.HERO_IDS.has(Game.selected_hero) else "all")


func initial_focus() -> Control:
	return _tabs[filter]


func show_filter(id: String) -> void:
	filter = id
	for k in _tabs:
		MenuKit.select_tab(_tabs[k], k == id)
	_rebuild()


## The upgrades the current tab lists: what can be bought now, then the rest in shop order, then
## what is already owned.
func listed_upgrades() -> Array:
	var list := Upgrades.stock(save, Upgrades.open_world(save)).filter(func(d: Dictionary) -> bool:
		match filter:
			"all":
				return true
			"shared":
				return _is_shared(d)
		return Upgrades.applies_to(d, filter))
	return _sorted(list, func(id: String) -> bool: return Upgrades.owned(save, id), func(id: String) -> bool: return Upgrades.can_buy(save, id))


## The charms of the worlds reached so far (and any already found), sorted like the upgrades.
func listed_charms() -> Array:
	var world := Upgrades.open_world(save)
	var list := Db.charms().values().filter(func(d: Dictionary) -> bool:
		return int(d.get("world", 1)) <= world and not bool(d.get("prize", false)) or Charms.owned(save, str(d.id)))
	return _sorted(list, func(id: String) -> bool: return Charms.owned(save, id), func(id: String) -> bool: return Charms.can_buy(save, id))


static func _sorted(list: Array, owned: Callable, can: Callable) -> Array:
	var now := []
	var later := []
	var had := []
	for d: Dictionary in list:
		var id := str(d.get("id", ""))
		(had if owned.call(id) else (now if can.call(id) else later)).append(d)
	return now + later + had


static func _is_shared(d: Dictionary) -> bool:
	return str(d.get("hero", "")) == "shared" or bool(d.get("shared_effect", false))


## A tab's or an upgrade's owner by first name: "Totoy", "Nene", "Teks", "Shared", "All".
static func _who(id: String) -> String:
	return id.capitalize()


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
	for box in [_wallet, _body]:
		for c in (box as Control).get_children():
			(box as Control).remove_child(c)
			c.queue_free()
	var have := {"gold": save.wallet.gold}
	for m in Wallet.MATERIALS:
		if save.wallet.known(m, Upgrades.open_world(save)):
			have[m] = save.wallet.amount(m)
	_wallet.add_child(MenuKit.amounts(have, null, 22))
	_body.add_child(UiKit.label("Upgrades", 26, UiKit.ACCENT))
	for d: Dictionary in listed_upgrades():
		var id := str(d.get("id", ""))
		var owner_id := "shared" if _is_shared(d) else str(d.get("hero", ""))
		_add_row(owner_id, str(d.get("name", id)), str(d.get("text", "")), d.get("cost", {}),
				Upgrades.owned(save, id), Upgrades.can_buy(save, id), buy_upgrade.bind(id))
	_body.add_child(UiKit.label("Charms", 26, UiKit.ACCENT))
	for c: Dictionary in listed_charms():
		var cid := str(c.id)
		_add_row("", str(c.get("name", cid)), str(c.get("text", "")), c.get("cost", {}),
				Charms.owned(save, str(cid)), Charms.can_buy(save, str(cid)), buy_charm.bind(str(cid)))
	_body.add_child(UiKit.label("Supplies", 26, UiKit.ACCENT))
	for e in Consumables.stock():
		var d: Dictionary = e
		var id := str(d.get("id", ""))
		var n := Consumables.count(save, id)
		_add_row("", "%s  %d / %d" % [str(d.get("name", id)), n, Consumables.CARRY_LIMIT],
				str(d.get("text", "")), d.get("cost", {}), false, Consumables.can_buy(save, id),
				buy_consumable.bind(id), "You can't carry more" if n >= Consumables.CARRY_LIMIT else "")
	UiKit.restore_focus(_body, idx)


## `who`: a hero id or "shared" (an upgrade's owner), "" for goods anyone uses. `full` is the
## reason it can't be bought besides its cost.
func _add_row(who: String, title: String, text: String, cost: Variant, owned: bool, can: bool,
		on_buy: Callable, full := "") -> void:
	var row := MenuKit.row(_body)
	if Db.HERO_IDS.has(who):
		row.add_child(MenuKit.face(who, 52))
	var col := MenuKit.text_col(row)
	col.add_child(UiKit.label(title + ("  (every hero)" if who == "shared" else ""), 22,
			UiKit.MUTED if owned else UiKit.TEXT))
	col.add_child(UiKit.body(text, 20, UiKit.MUTED))
	if owned:
		row.add_child(MenuKit.chip("check", "Owned", 20, UiKit.OK))
		return
	var price := UiKit.vbox(2)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(price)
	var parts := MenuKit.amounts(cost, save.wallet, 20)
	parts.alignment = BoxContainer.ALIGNMENT_END
	price.add_child(parts)
	var why := full if full != "" else MenuKit.shortfall(cost, save.wallet)
	if not can and why != "":
		var l := UiKit.label(why, 18, UiKit.DANGER.lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
		l.name = "Why"
		price.add_child(l)
	var b := UiKit.button("Buy", UiKit.ACCENT if can else UiKit.PANEL, 20, 100)
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not can
	b.pressed.connect(on_buy)
	row.add_child(b)
