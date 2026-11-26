class_name WorldMap
extends Control
## The six worlds as panels in two columns (one on narrow screens), each with its four stage
## cards and a boss card. World 1 is playable; the rest are greyed "Coming soon".

signal stage_chosen(stage_id: String)
signal back_requested

const CARD_GAP := 6

var _first_card: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = PlaceholderArt.SKY_TOP.darkened(0.25)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var col := UiKit.vbox(10)
	margin.add_child(col)

	var head := UiKit.hbox(14)
	col.add_child(head)
	var back := UiKit.button("Back", UiKit.PANEL_LIGHT, 24, 130)
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	var title := UiKit.label("World Map", 40, UiKit.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var total := 0
	for id in Db.world_node_ids(1):
		total += Game.save.progress.star_count(id)
	head.add_child(UiKit.label("World 1 stars: %d / %d" % [total, Db.world_node_ids(1).size() * 3], 22, Color("#ffd24a")))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2 if get_viewport_rect().size.x >= 1000.0 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	for n in range(1, 7):
		var w := _world_panel(n)
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(w)
	if _first_card != null:
		_first_card.grab_focus.call_deferred()


func _world_panel(n: int) -> Control:
	var world := Db.world(n)
	var open := bool(world.get("open", false))
	var col := LobbyMath.world_color(n)
	var p := UiKit.panel(col.darkened(0.55), 16, 12)
	p.add_theme_stylebox_override("panel", UiKit.box(col.darkened(0.6), 16, 3, col.lightened(0.1) if open else Color(1, 1, 1, 0.12), 12))
	var v := UiKit.vbox(8)
	p.add_child(v)
	var head := UiKit.hbox(10)
	v.add_child(head)
	var badge := UiKit.label("%d" % n, 26, UiKit.BG, HORIZONTAL_ALIGNMENT_CENTER)
	badge.add_theme_constant_override("outline_size", 0)
	badge.custom_minimum_size = Vector2(40, 40)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_stylebox_override("normal", UiKit.box(col.lightened(0.3), 20, 0, Color.TRANSPARENT, 0))
	head.add_child(badge)
	var name_l := UiKit.label(str(world.get("name", "")), 26, UiKit.TEXT if open else UiKit.MUTED)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	head.add_child(name_l)
	if not open:
		head.add_child(UiKit.label("Coming soon", 20, UiKit.MUTED))
	else:
		head.add_child(UiKit.label("Boss: " + str(world.get("boss", "")), 18, Color("#e8806f")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", CARD_GAP)
	v.add_child(row)
	for st: Dictionary in world.get("stages", []):
		var id := str(st.get("id", ""))
		var card := StageCard.make(id, str(st.get("name", "")), bool(st.get("boss", false)),
				LobbyMath.card_state(Game.save.progress, id), Game.save.progress.star_count(id))
		card.chosen.connect(func(sid: String): stage_chosen.emit(sid))
		row.add_child(card)
		if _first_card == null and card.playable:
			_first_card = card
	return p
