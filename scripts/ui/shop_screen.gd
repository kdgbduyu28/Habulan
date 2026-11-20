class_name ShopScreen
extends CanvasLayer
## Aling Nena's sari-sari store: sell gear, buy potion slots.

signal closed

var _list: VBoxContainer
var _gold: Label
var _slot_btn: Button


func open() -> void:
	layer = 35
	add_child(UiKit.dimmer(0.7))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + k, 16)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	var panel := UiKit.panel()
	margin.add_child(panel)
	var col := UiKit.vbox(12)
	panel.add_child(col)
	var head := UiKit.hbox(10)
	col.add_child(head)
	var title := UiKit.label("Sari-sari ni Aling Nena", 30, UiKit.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_b := UiKit.button("Close", UiKit.PANEL_LIGHT, 22, 110)
	close_b.pressed.connect(func():
		Game.persist()
		closed.emit()
		queue_free())
	head.add_child(close_b)
	_gold = UiKit.label("", 26, Color("#ffd86b"))
	col.add_child(_gold)
	_slot_btn = UiKit.button("", UiKit.ACCENT, 22)
	_slot_btn.pressed.connect(func():
		if Shop.buy_potion_slot(Game.save):
			Audio.sfx("coins")
			Game.persist()
		_refresh())
	col.add_child(_slot_btn)
	col.add_child(UiKit.label("Sell gear", 22, UiKit.MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list = UiKit.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_refresh()


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	_gold.text = "%d gold" % Game.save.gold
	var slots := Game.save.potion_slots
	if slots >= Shop.MAX_POTION_SLOTS:
		_slot_btn.text = "Potion slots: %d (max)" % slots
		_slot_btn.disabled = true
	else:
		_slot_btn.text = "Buy potion slot %d to %d  (%d gold)" % [slots, slots + 1, Shop.slot_upgrade_price(slots)]
		_slot_btn.disabled = not Shop.can_buy_potion_slot(Game.save)
	var items := Game.save.stash.items()
	items.sort_custom(func(a, b): return Shop.sell_price(a) < Shop.sell_price(b))
	if items.is_empty():
		_list.add_child(UiKit.body("Nothing to sell yet. Bring me what you find in the dungeons!", 20, UiKit.MUTED))
	for it in items:
		var row := UiKit.hbox(10)
		var name_l := UiKit.label("%s · Lv %d" % [it.display_name(), it.item_level], 20, it.color())
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		row.add_child(name_l)
		var wearer := Game.save.roster.wearer_of(it.uid)
		var b := UiKit.button("Sell %d gold" % Shop.sell_price(it), UiKit.PANEL_LIGHT, 20, 160)
		if wearer != "":
			b.text = "Worn by %s" % Db.class_def(wearer).name
			b.disabled = true
		else:
			b.pressed.connect(func():
				Shop.sell(Game.save, it.uid)
				Audio.sfx("coins")
				Game.persist()
				_refresh())
		row.add_child(b)
		_list.add_child(row)
