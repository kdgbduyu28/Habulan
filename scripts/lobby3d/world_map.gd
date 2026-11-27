class_name WorldMap
extends VBoxContainer
## The world map (START ADVENTURE): six world panels in a horizontal scroll. World 1 is open:
## its 6 level cards show the name, a done check and one slot per hero extra (filled in the
## hero's colour when found, else empty with the hero's initial); a card that can't be played
## yet reads "Locked" or "Coming soon". Worlds 2–6 show their name, a dark boss silhouette and
## "Coming soon". A "Dev rooms" strip sits under World 1. Tapping an open card builds a
## LevelPanel and emits `level_requested` (the lobby shows it in a panel).

signal level_requested(panel: LevelPanel)

const CARD_SIZE := Vector2(230, 150)
const SLOT := 26

var save: SaveGame
## Level id -> card Button (World 1 levels and dev rooms).
var cards: Dictionary = {}
## Level id -> [slot Controls], each with meta "hero" and "found".
var slots: Dictionary = {}
## World number -> its panel.
var worlds: Dictionary = {}
var _row: HBoxContainer


func setup(p_save: SaveGame) -> void:
	save = p_save
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)
	_row = UiKit.hbox(18)
	scroll.add_child(_row)
	refresh()


## Rebuilds every world panel from the save.
func refresh() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	cards.clear()
	slots.clear()
	worlds.clear()
	for w in range(1, Campaign.WORLDS + 1):
		var p := _world_panel(w)
		_row.add_child(p)
		worlds[w] = p


func world_count() -> int:
	return worlds.size()


## "open" for a world with playable content (World 1), else "coming_soon".
func world_status(w: int) -> String:
	return "open" if Campaign.world_open(w) else "coming_soon"


## Campaign.card(save, id) plus `status` ("open" | "locked" | "coming_soon").
func card_info(id: String) -> Dictionary:
	var c := Campaign.card(save, id)
	c["status"] = status_for(c)
	return c


## A card's state: not playable (no layout yet) -> "coming_soon"; playable but the level
## before isn't cleared -> "locked"; otherwise "open".
static func status_for(card: Dictionary) -> String:
	if not bool(card.get("playable", false)):
		return "coming_soon"
	if not bool(card.get("unlocked", false)):
		return "locked"
	return "open"


func dev_room_ids() -> Array:
	return Campaign.dev_rooms()


## Opens the level panel for an open card (emits level_requested); null for any other card.
func open_level(id: String) -> LevelPanel:
	if status_for(Campaign.card(save, id)) != "open":
		return null
	var panel := LevelPanel.new()
	panel.setup(save, id)
	level_requested.emit(panel)
	return panel


func _world_panel(w: int) -> PanelContainer:
	var def := Db.world(w)
	var p := UiKit.panel(UiKit.PANEL_LIGHT if w == 1 else UiKit.PANEL, 18, 16)
	p.custom_minimum_size = Vector2(760 if w == 1 else 380, 0)
	var col := UiKit.vbox(12)
	p.add_child(col)
	col.add_child(UiKit.label("World %d" % w, 20, UiKit.MUTED))
	col.add_child(UiKit.label(str(def.get("name", "World %d" % w)), 30, UiKit.ACCENT))
	if world_status(w) != "open":
		col.add_child(_silhouette())
		col.add_child(UiKit.label(str(def.get("boss", "")), 22, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		col.add_child(UiKit.label("Coming soon", 26, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
		return p
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for d in Campaign.levels(w):
		grid.add_child(_card(str((d as Dictionary).get("id", ""))))
	if w == 1:
		col.add_child(UiKit.label("Dev rooms", 24, UiKit.MUTED))
		var strip := UiKit.hbox(12)
		col.add_child(strip)
		for id in dev_room_ids():
			strip.add_child(_card(str(id)))
	return p


## The boss of a closed world: a dark rounded shape standing in for its silhouette.
func _silhouette() -> Control:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(0, 200)
	var shape := Panel.new()
	shape.custom_minimum_size = Vector2(130, 180)
	var sb := UiKit.box(Color("#0c0a10"), 60, 3, Color(1, 1, 1, 0.12), 0)
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	shape.add_theme_stylebox_override("panel", sb)
	c.add_child(shape)
	return c


func _card(id: String) -> Button:
	var info := card_info(id)
	var status := str(info.status)
	var b := Button.new()
	b.custom_minimum_size = CARD_SIZE
	b.focus_mode = Control.FOCUS_ALL
	b.disabled = status != "open"
	var bg := UiKit.PANEL if status == "open" else UiKit.PANEL.darkened(0.35)
	b.add_theme_stylebox_override("normal", UiKit.box(bg, 14, 2, Color(1, 1, 1, 0.1)))
	b.add_theme_stylebox_override("hover", UiKit.box(bg.lightened(0.1), 14, 2, UiKit.ACCENT))
	b.add_theme_stylebox_override("pressed", UiKit.box(bg.darkened(0.2), 14, 2, UiKit.ACCENT))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, 14, 3, UiKit.ACCENT))
	b.add_theme_stylebox_override("disabled", UiKit.box(bg, 14, 2, Color(1, 1, 1, 0.05)))
	b.pressed.connect(open_level.bind(id))
	var col := UiKit.vbox(6)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 12
	col.offset_right = -12
	col.offset_top = 10
	col.offset_bottom = -10
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var head := UiKit.hbox(6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	var name_l := UiKit.label(str(info.name), 22, UiKit.TEXT if status == "open" else UiKit.MUTED)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(name_l)
	if bool(info.cleared):
		head.add_child(UiKit.label("Done", 18, UiKit.OK))
	var line := ""
	match status:
		"locked":
			line = "Locked"
		"coming_soon":
			line = "Coming soon"
		_:
			line = "Dev room" if str(info.kind) == "dev" else "Rec. Lv %d" % int(info.recommended)
	col.add_child(UiKit.label(line, 17, UiKit.DANGER if status == "locked" else UiKit.MUTED))
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var list: Array = []
	for hero in Db.HERO_IDS:
		for e in ((info.extras as Dictionary).get(hero, []) as Array):
			var s := make_slot(hero, bool((e as Dictionary).get("found", false)))
			row.add_child(s)
			list.append(s)
	slots[id] = list
	cards[id] = b
	b.set_meta("status", status)
	return b


## One hero-extra slot: filled in the hero's colour when found, else empty with their initial.
static func make_slot(hero: String, found: bool, size_px := SLOT) -> Panel:
	var colour := Db.hex_color(str(Db.hero_def(hero).get("color", "#777777")))
	var s := Panel.new()
	s.custom_minimum_size = Vector2(size_px, size_px)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.set_meta("hero", hero)
	s.set_meta("found", found)
	var fill := colour if found else Color(0, 0, 0, 0.45)
	s.add_theme_stylebox_override("panel", UiKit.box(fill, size_px / 2, 2, colour, 0))
	if not found:
		var l := UiKit.label(str(Db.hero_def(hero).get("name", hero)).substr(0, 1), int(size_px * 0.6),
				colour.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s.add_child(l)
	return s
