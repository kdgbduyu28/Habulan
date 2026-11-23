class_name HeroCard
extends PanelContainer
## A hero's card under their seat: colour frame, face, name, level, role, HP bar, power and a
## one-line description. Tap (or Enter when focused) picks the hero.

signal picked(hero_id: String)

const CARD_W := 300

var hero_id := ""
var _lv: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _power: Label


static func make(id: String) -> HeroCard:
	var c := HeroCard.new()
	c.hero_id = id
	c._build()
	return c


func _build() -> void:
	custom_minimum_size = Vector2(CARD_W, 0)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var def := Db.hero_def(hero_id)
	var col := LobbyMath.hero_color(hero_id)
	set_meta("frame", col)
	var body := UiKit.vbox(6)
	add_child(body)
	var top := UiKit.hbox(10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(top)
	var face := LobbyArt.face_control(hero_id, 76)
	top.add_child(face)
	var names := UiKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	var nm := UiKit.label(str(def.get("name", hero_id)), 21, UiKit.TEXT)
	nm.clip_text = true
	names.add_child(nm)
	_lv = UiKit.label("", 22, col.lightened(0.25))
	names.add_child(_lv)
	names.add_child(UiKit.label(str(def.get("role", "")), 17, UiKit.MUTED))
	var hp_row := Control.new()
	hp_row.custom_minimum_size = Vector2(0, 24)
	body.add_child(hp_row)
	_hp_bar = UiKit.bar(UiKit.OK, 24)
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_row.add_child(_hp_bar)
	_hp_label = UiKit.label("", 17, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_row.add_child(_hp_label)
	_power = UiKit.label("", 20, UiKit.ACCENT)
	body.add_child(_power)
	var blurb := UiKit.body(str(def.get("blurb", "")), 16, UiKit.MUTED)
	blurb.max_lines_visible = 2
	blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	blurb.custom_minimum_size = Vector2(0, 42)
	body.add_child(blurb)
	_ignore_mouse(body)
	refresh(false)


## Everything inside the card lets clicks fall through to the card itself.
func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


func refresh(active: bool) -> void:
	var col: Color = get_meta("frame")
	var st := Game.stats(hero_id)
	var h := Game.save.roster.hero(hero_id)
	_lv.text = "Lv. %d" % h.level
	_hp_bar.max_value = st.max_hp
	_hp_bar.value = st.max_hp
	_hp_label.text = "HP %d" % roundi(st.max_hp)
	_power.text = "Power %d" % HeroStats.power_rating(st)
	add_theme_stylebox_override("panel", UiKit.box(
			UiKit.PANEL_LIGHT if active else UiKit.PANEL, 14, 5 if active else 3,
			col if active else col.darkened(0.45), 12))


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or event.is_action_pressed("ui_accept"):
		picked.emit(hero_id)
		accept_event()
