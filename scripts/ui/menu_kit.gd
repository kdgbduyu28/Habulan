class_name MenuKit
extends RefCounted
## Parts shared by the menu panels, on top of UiKit: tabs that show which one is on, rows on a
## card, and amounts with their icon (costs, rewards, the wallet).

const ICONS := {"gold": "coin", "wood": "wood", "metal_scraps": "scrap", "spirit_dust": "dust", "crystal_shards": "crystal", "sacred_sap": "sap", "echo_fragments": "echo",
		"xp": "star", "charm": "shield"}


## "metal_scraps" -> "metal scraps".
static func kind_name(kind: String) -> String:
	return kind.replace("_", " ")


## A tab button; `face` is a portrait id shown beside the text. Call select_tab for its look.
static func tab(text: String, min_w := 130, face := "") -> Button:
	var b := UiKit.button(text, UiKit.PANEL_LIGHT, 20, min_w)
	b.focus_mode = Control.FOCUS_ALL
	if face != "":
		b.icon = UiKit.portrait_texture(face)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 44)
	return b


## The tab on is gold with dark text; the others are dark and muted.
static func select_tab(b: Button, on: bool) -> void:
	b.set_meta("selected", on)
	var bg := UiKit.ACCENT if on else UiKit.PANEL_LIGHT
	var fg := UiKit.INK if on else UiKit.MUTED
	b.add_theme_stylebox_override("normal", UiKit.inked(bg))
	b.add_theme_stylebox_override("hover", UiKit.inked(bg.lightened(0.12)))
	b.add_theme_stylebox_override("pressed", UiKit.inked(bg.darkened(0.15)))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"font_focus_color"]:
		b.add_theme_color_override(state, fg)


## A vertical scroll that follows the keyboard / pad focus, with its VBox body as only child.
static func scroll_body(parent: Control, sep := 8) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	var body := UiKit.vbox(sep)
	pad.add_child(body)
	return body


## A list row on a card, added to `body`. Returns its HBox.
static func row(body: Control, lit := false) -> HBoxContainer:
	var card := PanelContainer.new()
	var sb := UiKit.box(UiKit.PANEL_LIGHT, 12, 2, UiKit.ACCENT if lit else Color(UiKit.EMBER, 0.45), 14)
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(card)
	var h := UiKit.hbox(14)
	card.add_child(h)
	return h


## A portrait for a row: round, however tall the row is.
static func face(id: String, size: int) -> Control:
	var p := UiKit.portrait(id, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func text_col(parent: Control, sep := 2) -> VBoxContainer:
	var col := UiKit.vbox(sep)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(col)
	return col


## Icon + text side by side ("coin 120").
static func chip(icon: String, text: String, size := 20, color := UiKit.TEXT) -> HBoxContainer:
	var h := UiKit.hbox(5)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(UiKit.icon_rect(icon, int(size * 1.35)))
	h.add_child(UiKit.label(text, size, color))
	return h


## One chip per entry of `amounts` ({kind: n}, {"charm": id}). With a `wallet`, a part it can't
## cover is red and has meta "short".
static func amounts(d: Variant, wallet: Wallet = null, size := 20, prefix := "") -> HBoxContainer:
	var h := UiKit.hbox(14)
	if not d is Dictionary:
		return h
	for k in d:
		var kind := str(k)
		var text := ""
		var short := false
		if kind == "charm":
			var c: Variant = Db.charms().get(str(d[k]), {})
			text = str((c as Dictionary).get("name", d[k])) if c is Dictionary else str(d[k])
		else:
			text = prefix + str(int(d[k])) + (" XP" if kind == "xp" else "")
			short = wallet != null and wallet.amount(kind) < int(d[k])
		var part := chip(str(ICONS.get(kind, "star")), text, size, UiKit.DANGER.lightened(0.2) if short else UiKit.TEXT)
		part.set_meta("kind", kind)
		part.set_meta("short", short)
		part.tooltip_text = kind_name(kind).capitalize()
		h.add_child(part)
	return h


## What the wallet lacks for `cost`: "Need 20 more gold, 2 more wood", or "".
static func shortfall(cost: Variant, wallet: Wallet) -> String:
	if not cost is Dictionary:
		return ""
	var parts := PackedStringArray()
	for k in cost:
		var n := int(cost[k]) - wallet.amount(str(k))
		if n > 0:
			parts.append("%d more %s" % [n, kind_name(str(k))])
	return "Need " + ", ".join(parts) if not parts.is_empty() else ""
