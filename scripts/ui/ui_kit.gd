class_name UiKit
extends RefCounted
## Shared look, after the owner's concept sheets: ink outlines, brush-stroke plates, ember colours,
## drawn portraits, big touch targets (>= 56 px). Art lives in assets/ui (tools/ui/*.sh make it);
## every texture getter returns null when a file is missing, and callers fall back to plain shapes.

const INK := Color("#0c070a")
const EMBER := Color("#a85c3f")
const BG := Color("#1b1214")
const PANEL := Color("#2a1d1f")
const PANEL_LIGHT := Color("#3a2a2c")
const ACCENT := Color("#ffb52e")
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


const UI_DIR := "res://assets/ui/"
## Side of a brush plate kept unstretched (texture px).
const BRUSH_EDGE := 58.0
## Each hero's brush colour (the name tags on the concept sheet).
const HERO_BRUSH := {"totoy": "gold", "nene": "pink", "teks": "purple"}
const BRUSH_COLORS := {"gold": Color("#ffb52e"), "pink": Color("#ff6fae"), "purple": Color("#b98aff"),
		"red": Color("#ff7a66"), "green": Color("#8fd98a"), "blue": Color("#8fb8ff")}

static var _font: Font


# --- art ------------------------------------------------------------------------------------

static func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A face for `id` (hero, monster, enemy kind or villager), or null.
static func portrait_texture(id: String) -> Texture2D:
	return _tex(UI_DIR + "faces/%s.png" % id)


## The hero's full drawing, or null.
static func hero_art(id: String) -> Texture2D:
	return _tex(UI_DIR + "art/%s.png" % id)


## A menu / HUD icon (assets/ui/icons), or null.
static func icon(id: String) -> Texture2D:
	return _tex(UI_DIR + "icons/%s.svg" % id)


## An icon as a Control of `size` px that ignores the mouse.
static func icon_rect(id: String, size := 32) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(id)
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A brush-stroke plate: red gold pink purple green blue (ink with that rim), ink, solid_gold or
## solid_red. It stretches in the middle; the ragged ends keep their width.
static func brush(style: String, pad_x := 34.0, pad_y := 12.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = _tex(UI_DIR + "brush/%s.png" % style)
	s.texture_margin_left = BRUSH_EDGE
	s.texture_margin_right = BRUSH_EDGE
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func brush_label(text: String, size: int, style: String, color := TEXT) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", brush(style, 26.0 + size * 0.5, 5.0 + size * 0.22))
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.name = "Text"
	p.add_child(l)
	return p


## The big call to action: a solid gold brush stroke.
static func brush_button(text: String, size := 34, min_size := Vector2(320, 92)) -> Button:
	var b := button(text, ACCENT, size)
	b.custom_minimum_size = min_size
	var plain := brush("solid_gold")
	var lit := brush("solid_gold")
	lit.modulate_color = Color(1.12, 1.12, 1.05)
	var down := brush("solid_gold")
	down.modulate_color = Color(0.8, 0.75, 0.7)
	b.add_theme_stylebox_override("normal", plain)
	b.add_theme_stylebox_override("hover", lit)
	b.add_theme_stylebox_override("pressed", down)
	var ring := brush("solid_gold")
	ring.modulate_color = Color(1.25, 1.2, 1.1, 0.35)
	b.add_theme_stylebox_override("focus", ring)
	return b


# --- text, boxes, buttons --------------------------------------------------------------------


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
	b.add_theme_color_override("font_hover_pressed_color", text_col)
	b.add_theme_color_override("font_focus_color", text_col)
	b.add_theme_color_override("font_disabled_color", Color(text_col, 0.45))
	b.add_theme_stylebox_override("normal", inked(color))
	b.add_theme_stylebox_override("hover", inked(color.lightened(0.12)))
	b.add_theme_stylebox_override("pressed", inked(color.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", inked(color.darkened(0.55)))
	b.add_theme_stylebox_override("focus", focus_ring())
	b.pressed.connect(func(): Audio.sfx("ui_click"))
	return b


## A filled shape with the drawings' thick ink outline and a small drop shadow.
static func inked(color: Color, radius := 14, pad := 14) -> StyleBoxFlat:
	var s := box(color, radius, 4, INK, pad)
	s.shadow_color = Color(INK, 0.55)
	s.shadow_size = 1
	s.shadow_offset = Vector2(2, 4)
	return s


static func focus_ring(radius := 16) -> StyleBoxFlat:
	var s := box(Color.TRANSPARENT, radius, 3, Color("#ffe9b8"), 0)
	s.draw_center = false
	s.set_expand_margin_all(3.0)
	return s


static func panel(color := PANEL, radius := 18, pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", inked(color, radius, pad))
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
	var face := portrait_texture(id)
	if face != null:
		return _face(face, col, size)
	var p := Panel.new()
	p.custom_minimum_size = Vector2(size, size)
	p.add_theme_stylebox_override("panel", box(col, size / 2, 4, INK, 0))
	var l := label(initial, int(size * 0.5), TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


const FACE_SHADER := """
shader_type canvas_item;
uniform vec4 back : source_color = vec4(0.4, 0.2, 0.2, 1.0);
uniform vec4 ink : source_color = vec4(0.05, 0.03, 0.04, 1.0);
uniform float rim = 0.06;
varying float fade;
void vertex() {
	fade = COLOR.a;
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float aa = fwidth(d);
	vec4 t = texture(TEXTURE, UV);
	vec3 c = mix(back.rgb * (1.15 - 0.45 * UV.y), t.rgb, t.a);
	c = mix(c, ink.rgb, smoothstep(1.0 - rim * 2.0 - aa, 1.0 - rim * 2.0, d));
	COLOR = vec4(c, (1.0 - smoothstep(1.0 - aa, 1.0, d)) * fade);
}
"""
static var _face_shader: Shader


## A drawn face in an inked disc.
static func _face(tex: Texture2D, back: Color, size: int) -> Control:
	if _face_shader == null:
		_face_shader = Shader.new()
		_face_shader.code = FACE_SHADER
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _face_shader
	m.set_shader_parameter("back", back.darkened(0.25))
	r.material = m
	return r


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
