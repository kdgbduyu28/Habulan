class_name Lobby
extends Control
## The home screen: a moonlit campfire with the three heroes, hero cards, the right-side
## menu (Inventory, Skills, Upgrade, Quests, Settings, Exit Game), coins/crystals and
## START ADVENTURE, which opens the world map. Panels open as modal frames.

const MENU_W := 236
const SEAT_GAP := 18
const SEAT_ROW_H := 300.0

var _seats := {}   # hero id -> HeroSeat
var _cards := {}   # hero id -> HeroCard
var _coins: Label
var _crystals: Label
var _quest_dot: Control
var _start: Button
var _modals: Array = []   # open PanelFrames, top last
var _map: WorldMap
var _ui: Control          # the lobby's own UI layer (menu, cards, START)
var _openers := {}        # PanelFrame -> control that had focus when it opened


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Audio.music("lobby")
	if not Quests.refresh(Game.save).is_empty():
		Game.persist()
	var back := LobbyBackdrop.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_build_ui()
	_refresh()
	if Game.reopen_map:
		Game.reopen_map = false
		_open_map()
	else:
		_start.grab_focus.call_deferred()
	_run_dialogues()


# --- layout --------------------------------------------------------------------------

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	_ui = margin
	var col := UiKit.vbox(6)
	margin.add_child(col)
	col.add_child(_top_bar())
	var body := UiKit.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	center.add_child(_hero_area())
	body.add_child(_right_column())


func _top_bar() -> Control:
	var bar := UiKit.hbox(16)
	var logo := UiKit.label("HABULAN", 56, UiKit.ACCENT)
	logo.add_theme_constant_override("outline_size", 10)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(logo)
	_coins = UiKit.label("", 26, UiKit.TEXT)
	bar.add_child(_chip(_Gem.make(false), _coins))
	_crystals = UiKit.label("", 26, UiKit.TEXT)
	bar.add_child(_chip(_Gem.make(true), _crystals))
	return bar


func _chip(icon: Control, label: Label) -> Control:
	var p := UiKit.panel(Color(0, 0, 0, 0.45), 22, 12)
	var row := UiKit.hbox(8)
	p.add_child(row)
	row.add_child(icon)
	row.add_child(label)
	return p


func _hero_area() -> Control:
	var v := UiKit.vbox(8)
	var row := Control.new()
	row.custom_minimum_size = Vector2(3 * HeroCard.CARD_W + 2 * SEAT_GAP, SEAT_ROW_H)
	v.add_child(row)
	var drop := [30.0, 0.0, 30.0]
	for i in Roster.HERO_IDS.size():
		var id: String = Roster.HERO_IDS[i]
		var seat := HeroSeat.make(id, i * 0.4)
		seat.position = Vector2(i * (HeroCard.CARD_W + SEAT_GAP), drop[i])
		seat.picked.connect(_on_hero_picked)
		row.add_child(seat)
		_seats[id] = seat
	var fire := LobbyFire.new()
	fire.size = Vector2(240, 150)
	fire.position = Vector2(row.custom_minimum_size.x * 0.5 - 120.0, SEAT_ROW_H - 150.0)
	row.add_child(fire)
	var cards := UiKit.hbox(SEAT_GAP)
	v.add_child(cards)
	for id in Roster.HERO_IDS:
		var card := HeroCard.make(id)
		card.picked.connect(_on_hero_picked)
		cards.add_child(card)
		_cards[id] = card
	return v


func _right_column() -> Control:
	var v := UiKit.vbox(10)
	v.custom_minimum_size = Vector2(MENU_W, 0)
	var menu := UiKit.panel(Color(0.08, 0.06, 0.08, 0.82), 18, 12)
	v.add_child(menu)
	var list := UiKit.vbox(8)
	menu.add_child(list)
	list.add_child(_menu_button("Inventory", _open_inventory))
	list.add_child(_menu_button("Skills", _open_skills))
	list.add_child(_menu_button("Upgrade", _open_tao))
	var quests := _menu_button("Quests", _open_quests)
	_quest_dot = Panel.new()
	_quest_dot.add_theme_stylebox_override("panel", UiKit.box(UiKit.DANGER, 10, 2, Color.WHITE, 0))
	_quest_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_dot.anchor_left = 1.0
	_quest_dot.anchor_right = 1.0
	_quest_dot.offset_left = -28.0
	_quest_dot.offset_right = -8.0
	_quest_dot.offset_top = 8.0
	_quest_dot.offset_bottom = 28.0
	quests.add_child(_quest_dot)
	list.add_child(quests)
	list.add_child(_menu_button("Settings", _open_settings))
	if not OS.has_feature("web"):
		list.add_child(_menu_button("Exit Game", get_tree().quit, Color("#6b2a2a")))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	_start = UiKit.button("START ADVENTURE", UiKit.ACCENT, 28, MENU_W)
	_start.custom_minimum_size = Vector2(MENU_W, 84)
	_start.focus_mode = Control.FOCUS_ALL
	_start.pressed.connect(_open_map)
	v.add_child(_start)
	return v


func _menu_button(text: String, action: Callable, color := Color("#4a3426")) -> Button:
	var b := UiKit.button(text, color, 26, MENU_W - 24)
	b.custom_minimum_size = Vector2(MENU_W - 24, 62)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	return b


# --- state ---------------------------------------------------------------------------

func _refresh() -> void:
	var save := Game.save
	_coins.text = str(save.coins)
	_crystals.text = str(save.crystals)
	_quest_dot.visible = LobbyMath.has_claimable(save)
	for id in Roster.HERO_IDS:
		var on: bool = id == save.active_hero
		(_seats[id] as HeroSeat).set_selected(on)
		(_cards[id] as HeroCard).refresh(on)


func _on_hero_picked(id: String) -> void:
	if id == Game.save.active_hero:
		return
	Audio.sfx("click")
	Game.set_active_hero(id)
	_refresh()


# --- dialogue ------------------------------------------------------------------------

func _lines(id: String) -> Array:
	var v: Variant = Db.dialogue().get(id, [])
	return v if v is Array else []


func _run_dialogues() -> void:
	var save := Game.save
	if not save.seen.has("intro"):
		await DialogueBox.show_lines(self, _lines("intro"))
		if not is_instance_valid(self):
			return
		save.seen["intro"] = true
		Game.persist()
	if save.progress.cleared.has("1-B") and not save.seen.has("after_boss"):
		await DialogueBox.show_lines(self, _lines("after_boss"))
		if not is_instance_valid(self):
			return
		save.seen["after_boss"] = true
		Game.persist()


# --- panels --------------------------------------------------------------------------

func _push(frame: PanelFrame, content: Control) -> void:
	if content.has_signal("changed"):
		content.connect("changed", _refresh)
	_openers[frame] = get_viewport().gui_get_focus_owner()
	add_child(frame)
	_modals.append(frame)
	frame.closed.connect(_on_modal_closed.bind(frame))
	_sync_focus_layers()
	frame.close_button.grab_focus()


func _on_modal_closed(frame: PanelFrame) -> void:
	_modals.erase(frame)
	_sync_focus_layers()
	_refresh()
	# Return focus to whatever opened the modal (a menu button, or a stage card on the map).
	var opener: Variant = _openers.get(frame)
	_openers.erase(frame)
	if is_instance_valid(opener) and opener is Control:
		(opener as Control).grab_focus.call_deferred()
	elif _modals.is_empty() and _map == null:
		_start.grab_focus.call_deferred()


## Focus trap: only the topmost layer (top modal, else the map, else the lobby UI) is
## reachable by keyboard / gamepad; the layers below get FOCUS_NONE until it closes.
func _sync_focus_layers() -> void:
	var layers: Array = [_ui]
	if _map != null:
		layers.append(_map)
	for m in _modals:
		layers.append(m)
	for i in layers.size():
		if is_instance_valid(layers[i]):
			_set_focus_locked(layers[i], i < layers.size() - 1)


func _set_focus_locked(n: Node, locked: bool) -> void:
	if n is Control:
		var c := n as Control
		if locked:
			if not c.has_meta("lobby_focus_mode") and c.focus_mode != Control.FOCUS_NONE:
				c.set_meta("lobby_focus_mode", c.focus_mode)
				c.focus_mode = Control.FOCUS_NONE
		elif c.has_meta("lobby_focus_mode"):
			c.focus_mode = c.get_meta("lobby_focus_mode")
			c.remove_meta("lobby_focus_mode")
	for ch in n.get_children():
		_set_focus_locked(ch, locked)


func _open(title: String, content: Control, w: float, h: float) -> void:
	_push(PanelFrame.make(title, content, get_viewport_rect().size, w, h), content)


func _open_inventory() -> void:
	_open("Inventory", InventoryPanel.new(), 1060.0, 600.0)


func _open_skills() -> void:
	_open("Skills", SkillsPanel.new(), 780.0, 560.0)


func _open_tao() -> void:
	_open("Upgrade", TaoPanel.new(), 960.0, 600.0)


func _open_quests() -> void:
	_open("Quests", QuestsPanel.new(), 860.0, 600.0)


func _open_settings() -> void:
	var s := SettingsPanel.new()
	s.stats_requested.connect(func(): _open("Playtest stats", StatsPanel.new(), 940.0, 560.0))
	_open("Settings", s, 580.0, 520.0)


func _open_map() -> void:
	if _map != null:
		return
	_map = WorldMap.new()
	_map.back_requested.connect(_close_map)
	_map.stage_chosen.connect(_on_stage_chosen)
	add_child(_map)
	_sync_focus_layers()


func _close_map() -> void:
	if _map != null:
		_map.queue_free()
		_map = null
		_sync_focus_layers()
		_start.grab_focus.call_deferred()


func _on_stage_chosen(id: String) -> void:
	var viewport := get_viewport_rect().size
	var frame := StagePanel.open(id, viewport)
	_push(frame, frame)


# --- back / pause --------------------------------------------------------------------

## Closes the top panel; else leaves the map for the campfire; else (Android only) quits.
func go_back() -> void:
	if not _modals.is_empty():
		(_modals.back() as PanelFrame).close()
	elif _map != null:
		_close_map()
	elif OS.has_feature("android"):
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not get_tree().paused:
		go_back()


## A coin or crystal drawn next to a currency amount.
class _Gem extends Control:
	var crystal := false

	static func make(is_crystal: bool) -> _Gem:
		var g := _Gem.new()
		g.crystal = is_crystal
		g.custom_minimum_size = Vector2(30, 30)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return g

	func _draw() -> void:
		var c := size * 0.5
		if crystal:
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -14), c + Vector2(11, -2), c + Vector2(0, 14), c + Vector2(-11, -2)]), Color("#5ab8ff"))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -14), c + Vector2(11, -2), c + Vector2(0, -2)]), Color("#b8e4ff"))
		else:
			draw_circle(c, 13.0, Color("#b07a1a"))
			draw_circle(c, 10.5, Color("#f2c04a"))
			draw_circle(c + Vector2(-2, -2), 4.0, Color("#fde28a"))
