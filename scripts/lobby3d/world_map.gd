class_name WorldMap
extends VBoxContainer
## The world map (START ADVENTURE): six world panels in a horizontal scroll, with a row of world
## buttons above that jump to one. An open world's
## 6 level cards each show a picture of the level, its name, a done tick and one slot per hero
## extra (filled in the hero's colour when found, else empty with the hero's initial); a card
## that can't be played yet is dark, with a lock. Closed worlds show their name, their boss's
## darkened drawing and "Coming soon". Debug builds have a "Dev rooms" strip under World 1. Tapping an open card builds a
## LevelPanel and emits `level_requested` (the lobby shows it in a panel).

signal level_requested(panel: LevelPanel)
signal nights_requested(panel: NightsPanel)

const CARD_SIZE := Vector2(236, 226)
## With the dawn trials switch under the map there is less room, and both rows must still fit.
const CARD_SHORT := 192.0
const DEV_CARD_HEIGHT := 80.0
const SLOT := 26
## Each world whose boss has a drawing (UiKit.portrait_texture). The White Lady is the multo.
const BOSS_ART := {1: "aswang", 2: "duwende_king", 3: "tikbalang", 4: "kapre", 5: "multo", 6: "hari"}

var save: SaveGame
## The dev rooms strip (set it before setup).
var show_dev := OS.is_debug_build()
## Level id -> card Button (World 1 levels and dev rooms).
var cards: Dictionary = {}
## Level id -> [slot Controls], each with meta "hero" and "found".
var slots: Dictionary = {}
## World number -> its panel.
var worlds: Dictionary = {}
## World number -> its button in the top row.
var tabs: Dictionary = {}
var _row: HBoxContainer
var _scroll: ScrollContainer
var _name: Label


func setup(p_save: SaveGame) -> void:
	save = p_save
	var bar := UiKit.hbox(8)
	add_child(bar)
	for w in range(1, Campaign.WORLDS + 1):
		var b := MenuKit.tab(str(w), 62)
		b.tooltip_text = str(Db.world(w).get("name", ""))
		b.pressed.connect(show_world.bind(w))
		bar.add_child(b)
		tabs[w] = b
	_name = UiKit.label("", 24, UiKit.ACCENT)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_name)
	if SixNights.is_known(save):
		var nights := UiKit.button("Six nights", UiKit.ACCENT, 22, 190)
		nights.name = "Nights"
		nights.focus_mode = Control.FOCUS_ALL
		nights.pressed.connect(open_nights)
		bar.add_child(nights)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.get_h_scroll_bar().value_changed.connect(func(_v: float) -> void: _mark_world())
	if not show_dev:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	add_child(scroll)
	_row = UiKit.hbox(18)
	_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_row)
	DawnTrials.add_switch(self, save)
	refresh()
	_open_on_next.call_deferred()


## Opens the map on the world the player is up to. Waits for the panels to have their places.
func _open_on_next() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		show_world(maxi(1, Campaign.next_level(save).get_slice("-", 0).to_int()))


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


## Brings world `w` to the left edge (its button in the row above).
func show_world(w: int) -> void:
	var p := worlds.get(w) as Control
	if p != null:
		_scroll.scroll_horizontal = int(p.position.x)
		_mark_world(w)


## Lights the button of the world most in view and names it.
func _mark_world(w := 0) -> void:
	if w == 0:
		w = 1
		var mid := float(_scroll.scroll_horizontal) + _scroll.size.x * 0.5
		for k in worlds:
			if (worlds[k] as Control).position.x <= mid:
				w = int(k)
	for k in tabs:
		MenuKit.select_tab(tabs[k], int(k) == w)
	_name.text = str(Db.world(w).get("name", ""))


## The next level to clear, else the first card that can be played.
func initial_focus() -> Control:
	var next := Campaign.next_level(save)
	if cards.has(next):
		return cards[next]
	var list := UiKit.focusables(_row)
	return list[0] if not list.is_empty() else null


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


## The six bosses in a row (emits nights_requested); null before the ending.
func open_nights() -> NightsPanel:
	if not SixNights.is_known(save):
		return null
	var panel := NightsPanel.new()
	panel.setup(save)
	nights_requested.emit(panel)
	return panel


func _world_panel(w: int) -> PanelContainer:
	var def := Db.world(w)
	var open := world_status(w) == "open"
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_LIGHT if open else UiKit.BG, 18, 3, UiKit.INK, 16))
	p.custom_minimum_size = Vector2(0 if open else 330, 0)
	var col := UiKit.vbox(10)
	p.add_child(col)
	var head := UiKit.hbox(12)
	col.add_child(head)
	head.add_child(UiKit.label("World %d" % w, 20, UiKit.MUTED))
	head.add_child(UiKit.label(str(def.get("name", "World %d" % w)), 26 if open else 22,
			UiKit.ACCENT if open else UiKit.MUTED))
	if not open:
		var boss := _boss_art(w)
		boss.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(boss)
		col.add_child(UiKit.label(str(def.get("boss", "")), 28, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
		col.add_child(UiKit.brush_label("Coming soon", 20, "ink", UiKit.MUTED))
		return p
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for d in Campaign.levels(w):
		grid.add_child(_card(str((d as Dictionary).get("id", ""))))
	if w == 1 and show_dev:
		col.add_child(UiKit.label("Dev rooms", 20, UiKit.MUTED))
		var strip := UiKit.hbox(12)
		col.add_child(strip)
		for id in dev_room_ids():
			strip.add_child(_card(str(id), DEV_CARD_HEIGHT))
	return p


## A closed world's boss: its drawing, darkened and fading into the panel at the bottom, or a
## plain shape when it has none.
func _boss_art(w: int) -> Control:
	var tex := UiKit.portrait_texture(str(BOSS_ART.get(w, "")))
	if tex != null:
		var box := Control.new()
		box.custom_minimum_size = Vector2(0, 200)
		box.clip_contents = true
		var r := TextureRect.new()
		r.name = "BossArt"
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.modulate = Color(0.42, 0.36, 0.48)
		box.add_child(r)
		var fade := TextureRect.new()
		var ramp := GradientTexture2D.new()
		ramp.fill_to = Vector2(0, 1)
		ramp.gradient = Gradient.new()
		ramp.gradient.colors = PackedColorArray([Color(UiKit.BG, 0.0), Color(UiKit.BG, 0.0), UiKit.BG])
		ramp.gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		fade.texture = ramp
		fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_child(fade)
		return box
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(0, 200)
	var shape := Panel.new()
	shape.custom_minimum_size = Vector2(170, 230)
	var sb := UiKit.box(UiKit.INK, 80, 3, Color(UiKit.EMBER, 0.4), 0)
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	shape.add_theme_stylebox_override("panel", sb)
	c.add_child(shape)
	return c


## `art` in an ink frame of `size_px`.
static func framed(art: Control, size_px: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size_px
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	c.add_child(art)
	c.add_child(_rim())
	return c


static func _rim() -> Panel:
	var rim := Panel.new()
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiKit.box(Color.TRANSPARENT, 14, 6, UiKit.INK, 0)
	sb.draw_center = false
	rim.add_theme_stylebox_override("panel", sb)
	return rim


func _card(id: String, height := 0.0) -> Button:
	if height <= 0.0:
		height = CARD_SHORT if DawnTrials.is_known(save) else CARD_SIZE.y
	var info := card_info(id)
	var status := str(info.status)
	var open := status == "open"
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_SIZE.x, height)
	b.focus_mode = Control.FOCUS_ALL
	b.disabled = not open
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, UiKit.inked(UiKit.PANEL))
	b.add_theme_stylebox_override("focus", UiKit.focus_ring())
	b.pressed.connect(open_level.bind(id))
	b.pressed.connect(func() -> void: Audio.sfx("ui_click"))
	var art := MoodArt.make(id, 0.0 if open else 0.6)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	b.add_child(art)
	if str(info.kind) == "boss":
		_add_boss_face(b, open, str(BOSS_ART.get(int(Campaign.find(id).get("world", 1)), "")))
	var foot := ColorRect.new()
	foot.color = Color(UiKit.INK, 0.82)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -68
	foot.offset_left = 5
	foot.offset_right = -5
	foot.offset_bottom = -5
	b.add_child(foot)
	b.add_child(_rim())
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.15, 1.15, 1.15) if open else Color.WHITE)
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	var col := UiKit.vbox(2)
	col.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	col.offset_left = 14
	col.offset_right = -14
	col.offset_top = -66
	col.offset_bottom = -9
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.add_child(UiKit.label(str(info.name), 21, UiKit.TEXT if open else UiKit.MUTED))
	var line := ""
	match status:
		"locked":
			line = "Clear the level before"
		"coming_soon":
			line = "Coming soon"
		_:
			line = "Dev room" if str(info.kind) == "dev" else "Rec. Lv %d" % int(info.recommended)
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var note := UiKit.label(line, 19, UiKit.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	var list: Array = []
	for hero in Db.HERO_IDS:
		for e in ((info.extras as Dictionary).get(hero, []) as Array):
			var s := make_slot(hero, bool((e as Dictionary).get("found", false)))
			s.visible = open
			row.add_child(s)
			list.append(s)
	if bool(info.cleared):
		b.add_child(_badge("check", "Done", Vector2(-50, 10), 40))
	elif not open:
		b.add_child(_badge("padlock", "Lock", Vector2(-50, 10), 40))
	slots[id] = list
	cards[id] = b
	b.set_meta("status", status)
	return b


func _badge(icon: String, node_name: String, at: Vector2, size_px: int) -> Control:
	var disc := Panel.new()
	disc.name = node_name
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, size_px / 2, 3, UiKit.INK, 0))
	disc.anchor_left = 1.0
	disc.anchor_right = 1.0
	disc.offset_left = at.x
	disc.offset_top = at.y
	disc.offset_right = at.x + size_px
	disc.offset_bottom = at.y + size_px
	var pic := UiKit.icon_rect(icon, 0)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	disc.add_child(pic)
	return disc


## The boss level's card shows who waits there.
func _add_boss_face(b: Button, open: bool, boss: String) -> void:
	var tex := UiKit.portrait_texture(boss)
	if tex == null:
		return
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	r.offset_bottom = -66
	r.modulate = Color.WHITE if open else Color(0.3, 0.26, 0.36)
	b.add_child(r)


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
