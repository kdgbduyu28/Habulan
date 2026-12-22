class_name HeroCard
extends Control
## The homepage's left side: the picked hero's full drawing in front of a blood moon, their brush
## name plate, a one-line blurb and three face chips that switch hero (`hero_picked`). It lets
## clicks through to the camp except on the chips.

signal hero_picked(id: String)

const CHIP := 92
const MOON_SHADER := """
shader_type canvas_item;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float disc = 1.0 - smoothstep(0.585, 0.6, d);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	float spots = smoothstep(0.075, 0.07, length(UV - vec2(0.38, 0.36))) + smoothstep(0.05, 0.045, length(UV - vec2(0.62, 0.3)))
			+ smoothstep(0.04, 0.035, length(UV - vec2(0.33, 0.6)));
	vec3 face = mix(vec3(1.0, 0.74, 0.40), vec3(0.95, 0.60, 0.28), clamp(spots, 0.0, 1.0) * 0.6);
	COLOR = vec4(mix(vec3(0.95, 0.35, 0.14), face, disc), max(disc, glow * 0.75) * COLOR.a);
}
"""

var hero_id := ""
## Hero id -> chip Button.
var chips: Dictionary = {}
var _art: TextureRect
var _plate: Control
var _blurb: Label
var _t := 0.0
var _slide := 0.0


func _init() -> void:
	name = "HeroCard"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var moon := ColorRect.new()
	moon.name = "Moon"
	var sh := Shader.new()
	sh.code = MOON_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	moon.material = sm
	moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moon)
	_art = TextureRect.new()
	_art.name = "Art"
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_plate = Control.new()
	_plate.name = "Plate"
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.anchor_top = 1.0
	_plate.anchor_bottom = 1.0
	_plate.offset_left = 38.0
	_plate.offset_top = -172.0
	_plate.rotation_degrees = -3.0
	add_child(_plate)
	var side := UiKit.vbox(12)
	side.name = "Side"
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.anchor_top = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = 470.0
	side.offset_bottom = -26.0
	side.offset_top = -26.0
	side.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(side)
	var strip := PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.INK, 0.72), 12, 0, Color.TRANSPARENT, 14))
	side.add_child(strip)
	_blurb = UiKit.body("", 18)
	_blurb.custom_minimum_size = Vector2(330, 0)
	strip.add_child(_blurb)
	var row := UiKit.hbox(16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(row)
	for id in Db.HERO_IDS:
		var b := Button.new()
		b.name = str(id)
		b.flat = true
		b.custom_minimum_size = Vector2(CHIP, CHIP)
		b.tooltip_text = str(Db.hero_def(id).get("name", id))
		b.focus_mode = Control.FOCUS_NONE  # left / right already switch hero
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var face := UiKit.portrait(id, CHIP - 12)
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.offset_left = 6
		face.offset_top = 6
		face.offset_right = -6
		face.offset_bottom = -6
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(face)
		var ring := Panel.new()
		ring.name = "Ring"
		ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rs := UiKit.box(Color.TRANSPARENT, CHIP / 2, 5, UiKit.ACCENT, 0)
		rs.draw_center = false
		ring.add_theme_stylebox_override("panel", rs)
		b.add_child(ring)
		b.pressed.connect(func() -> void: hero_picked.emit(id))
		row.add_child(b)
		chips[id] = b
	resized.connect(_place)
	_place()


func show_hero(_save: SaveGame, id: String) -> void:
	var fresh := id != hero_id
	hero_id = id
	for k in chips:
		var on: bool = k == id
		((chips[k] as Button).get_node("Ring") as Panel).visible = on
		(chips[k] as Button).modulate = Color.WHITE if on else Color(0.72, 0.68, 0.72)
	if not fresh:
		return
	_slide = 1.0
	_art.texture = UiKit.hero_art(id)
	var def := Db.hero_def(id)
	_blurb.text = str(def.get("blurb", ""))
	for c in _plate.get_children():
		_plate.remove_child(c)
		c.queue_free()
	var style := str(UiKit.HERO_BRUSH.get(id, "red"))
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", UiKit.brush(style, 52.0, 20.0))
	_plate.add_child(tag)
	var col := UiKit.vbox(-6)
	tag.add_child(col)
	var words := str(def.get("name", id)).split(" ", false, 1)
	col.add_child(UiKit.label(words[0].to_upper(), 30))
	col.add_child(UiKit.label((words[1] if words.size() > 1 else words[0]).to_upper(), 50,
			UiKit.BRUSH_COLORS.get(style, UiKit.ACCENT)))
	col.add_child(UiKit.label(str(def.get("role", "")).to_upper(), 17))


## The drawing and its moon scale with the window's height, never past 45 % of its width.
func _place() -> void:
	var h := minf(size.y * 0.9, size.x * 0.5)
	var moon := get_node("Moon") as Control
	moon.size = Vector2.ONE * h * 1.12
	moon.position = Vector2(size.x * 0.19 - moon.size.x * 0.5, size.y * 0.43 - moon.size.y * 0.5)
	_art.size = Vector2(h * 0.94, h)
	_art.position = Vector2(size.x * 0.205 - _art.size.x * 0.5, size.y - h)
	# Chips and blurb start where the drawing's feet end.
	(get_node("Side") as Control).offset_left = size.x * 0.205 + h * 0.33
	_art.pivot_offset = Vector2(_art.size.x * 0.5, _art.size.y)


func _process(delta: float) -> void:
	_t += delta
	_slide = move_toward(_slide, 0.0, delta * 4.0)
	var k := _slide * _slide
	_art.position.x = size.x * 0.205 - _art.size.x * 0.5 - 90.0 * k
	_art.modulate.a = 1.0 - k
	_art.scale = Vector2(1.0, 1.0 + 0.008 * sin(_t * 2.2))  # breathing


## Names of the owned upgrades whose effect reaches `id`, in shop order.
static func owned_upgrade_names(save: SaveGame, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	if save == null:
		return out
	for e in Db.upgrades():
		if not e is Dictionary:
			continue
		var d: Dictionary = e
		if Upgrades.owned(save, str(d.get("id", ""))) and Upgrades.applies_to(d, id):
			out.append(str(d.get("name", d.get("id", ""))))
	return out
