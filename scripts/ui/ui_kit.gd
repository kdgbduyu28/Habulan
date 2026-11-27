class_name UiKit
extends RefCounted
## Shared look: dark earthy panels, warm accents, big touch targets (>= 56 px).

const BG := Color("#1b1214")
const PANEL := Color("#2a1d1f")
const PANEL_LIGHT := Color("#3a2a2c")
const ACCENT := Color("#e0a54a")
const TEXT := Color("#f4ead8")
const MUTED := Color("#b8a891")
const DANGER := Color("#d9534f")
const OK := Color("#5fc46a")
const TOUCH := 56
## Portrait colours of the campfire NPCs (dialogue lines name them as `portrait`).
const NPC_COLORS := {
	"ermitanyo": Color("#7d6b4f"), "tao": Color("#3c4a6b"), "lola_ines": Color("#a0607a"),
	"mang_tonyo": Color("#6b7a3c"), "aling_rosa": Color("#b0703c"),
}


static var _font: Font


static func font() -> Font:
	if _font == null and ResourceLoader.exists("res://assets/fonts/lilita_one.ttf"):
		_font = load("res://assets/fonts/lilita_one.ttf") as Font
	return _font


static func box(color: Color, radius := 14, border := 0, border_color := Color.TRANSPARENT,
		pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s


static func label(text: String, size := 24, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 4 if size >= 22 else 0)
	if font() != null:
		l.add_theme_font_override("font", font())
	return l


static func body(text: String, size := 22, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, color := ACCENT, size := 24, min_w := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, TOUCH)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	if font() != null:
		b.add_theme_font_override("font", font())
	var text_col := BG if color.get_luminance() > 0.5 else TEXT
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", text_col)
	b.add_theme_color_override("font_pressed_color", text_col)
	b.add_theme_color_override("font_disabled_color", Color(text_col, 0.45))
	b.add_theme_stylebox_override("normal", box(color, 14))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.1), 14))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.2), 14))
	b.add_theme_stylebox_override("disabled", box(color.darkened(0.55), 14))
	b.pressed.connect(func(): Audio.sfx("ui_click"))
	return b


static func panel(color := PANEL, radius := 18, pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, 2, Color(1, 1, 1, 0.08), pad))
	return p


static func bar(fill: Color, height := 22, bg := Color(0, 0, 0, 0.55)) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	p.add_theme_stylebox_override("background", box(bg, 8, 0, Color.TRANSPARENT, 0))
	p.add_theme_stylebox_override("fill", box(fill, 8, 0, Color.TRANSPARENT, 0))
	return p


## Full-screen dimmer that eats input, for modal panels.
static func dimmer(alpha := 0.6) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func portrait(id: String, size := 64) -> Control:
	var col := Color("#777777")
	var initial := id.substr(0, 1).to_upper()
	if NPC_COLORS.has(id):
		col = NPC_COLORS[id]
		initial = id.substr(0, 1).to_upper()
	elif Db.heroes().has(id):
		col = Db.hex_color(Db.hero_def(id).get("color", "#777777"))
		initial = str(Db.hero_def(id).get("name", id)).substr(0, 1)
	elif Db.enemies().has(id):
		col = Db.hex_color(Db.enemy(id).get("color", "#777777")).darkened(0.2)
		initial = Db.enemy(id).name.substr(0, 1)
	var p := Panel.new()
	p.custom_minimum_size = Vector2(size, size)
	p.add_theme_stylebox_override("panel", box(col, size / 2, 3, Color(1, 1, 1, 0.5), 0))
	var l := label(initial, int(size * 0.5), TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


# --- focus helpers (keyboard / gamepad) ----------------------------------------------------

## Focusable, visible, enabled controls under `root`, in tree order.
static func focusables(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect_focusables(root, out)
	return out


static func _collect_focusables(n: Node, out: Array[Control]) -> void:
	if n is Control:
		var c := n as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() \
				and not (c is BaseButton and (c as BaseButton).disabled):
			out.append(c)
	for ch in n.get_children():
		_collect_focusables(ch, out)


## Index of the focused control among `root`'s focusables, or -1 when focus is elsewhere.
static func focus_index(root: Node) -> int:
	if not root.is_inside_tree():
		return -1
	var fo := root.get_viewport().gui_get_focus_owner()
	if fo == null or not root.is_ancestor_of(fo):
		return -1
	return focusables(root).find(fo)


## After a rebuild: refocus the control at `idx` (clamped), else the enclosing PanelFrame's
## Close button. Does nothing for idx < 0 (focus was not inside `root`).
static func restore_focus(root: Node, idx: int) -> void:
	if idx < 0 or not root.is_inside_tree():
		return
	await root.get_tree().process_frame   # removed children are gone by then
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	var list := focusables(root)
	if not list.is_empty():
		list[clampi(idx, 0, list.size() - 1)].grab_focus()
		return
	var n: Node = root.get_parent()
	while n != null:
		if n is PanelFrame:
			(n as PanelFrame).close_button.grab_focus()
			return
		n = n.get_parent()
