class_name TaoPanel
extends VBoxContainer
## Misteryosong Tao's stock: gear for coins or crystals. Buy is disabled when it can't be
## afforded or the bag is full.

signal changed

var _grid: GridContainer
var _note: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var head := UiKit.hbox(14)
	add_child(head)
	head.add_child(LobbyArt.npc_portrait("tao", 84))
	var say := UiKit.vbox(2)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(say)
	say.add_child(UiKit.label("Misteryosong Tao", 28, UiKit.ACCENT))
	say.add_child(UiKit.body("\"Hmm. Coins for the common, crystals for the rare. No haggling.\"", 20, UiKit.MUTED))
	_note = UiKit.label("", 20, UiKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	_refresh()


func _refresh() -> void:
	var focus_idx := UiKit.focus_index(self)
	var save := Game.save
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_note.text = "Bag %d / %d" % [save.stash.size(), Stash.CAPACITY]
	var entries := Tao.stock(save)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.get("currency", "") != b.get("currency", ""):
			return str(a.get("currency", "")) < str(b.get("currency", ""))
		return int(a.get("price", 0)) < int(b.get("price", 0)))
	for e: Dictionary in entries:
		_grid.add_child(_entry_card(e))
	UiKit.restore_focus(self, focus_idx)


func _entry_card(e: Dictionary) -> Control:
	var preview := Item.new()
	preview.base_id = str(e.get("base", ""))
	preview.rarity = clampi(int(e.get("rarity", 0)), 0, 3)
	preview.item_level = maxi(1, int(e.get("item_level", 1)))
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 14, 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_LIGHT, 14, 3, preview.color().darkened(0.3), 12))
	var row := UiKit.hbox(10)
	p.add_child(row)
	var info := UiKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(UiKit.label(preview.display_name(), 22, preview.color()))
	var heroes: Array = []
	for h in preview.allowed_heroes():
		heroes.append(str(Db.hero_def(str(h)).get("name", h)).get_slice(" ", 0))
	info.add_child(UiKit.label("%s  -  %s  -  %s" % [Item.RARITY_NAMES[preview.rarity],
			LobbyMath.SLOT_NAMES.get(preview.slot(), preview.slot()), ", ".join(heroes)], 16, UiKit.MUTED))
	info.add_child(UiKit.label("  ".join(preview.base_lines()), 18, UiKit.TEXT))
	var id := str(e.get("id", ""))
	var gems := str(e.get("currency", "coins")) == "crystals"
	var buy := UiKit.button("%d %s" % [int(e.get("price", 0)), "crystals" if gems else "coins"],
			Color("#5b9bd5") if gems else UiKit.ACCENT, 20, 150)
	buy.focus_mode = Control.FOCUS_ALL
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = not Tao.can_buy(Game.save, id)
	if Game.save.stash.is_full():
		buy.text = "Bag full"
	buy.pressed.connect(func(): _buy(id))
	row.add_child(buy)
	return p


func _buy(id: String) -> void:
	var item := Tao.buy(Game.save, id, Game.rng)
	if item == null:
		Audio.sfx("error")
		return
	Audio.sfx("coin")
	Game.persist()
	changed.emit()
	_refresh()
