class_name HeroSeat
extends Control
## One hero sitting on a log at the campfire: the cut pose (or the rig as a stand-in),
## an additive glow and a bouncing "P1" marker while selected, and a gentle breathing bob.
## Tapping the seat picks the hero.

signal picked(hero_id: String)

const SEAT_SIZE := Vector2(300, 270)
const SPRITE_BOX := Vector2(280, 250)

var hero_id := ""
var _glow: TextureRect
var _marker: Control
var _body: Control
var _bob: Tween
var _hop: Tween
var _phase := 0.0
var _selected := false


static func make(id: String, phase: float) -> HeroSeat:
	var s := HeroSeat.new()
	s.hero_id = id
	s._build(phase)
	return s


func _build(phase: float) -> void:
	custom_minimum_size = SEAT_SIZE
	size = SEAT_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := LobbyMath.hero_color(hero_id)

	_glow = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(col, 0.55))
	grad.set_color(1, Color(col, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_glow.texture = gt
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.position = Vector2(-10, 0)
	_glow.size = Vector2(320, 300)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)

	_body = _make_body()
	add_child(_body)

	var seat_log := _LogDraw.new()
	seat_log.position = Vector2(20, 205)
	seat_log.size = Vector2(260, 52)
	seat_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(seat_log)

	_marker = _make_marker()
	_marker.position = Vector2(SEAT_SIZE.x * 0.5 - 28, -34)
	add_child(_marker)

	_phase = phase
	set_selected(false)


func _ready() -> void:
	_bob = create_tween().set_loops()
	_bob.tween_interval(_phase)
	_bob.tween_property(_body, "position:y", 5.0, 1.3).set_trans(Tween.TRANS_SINE)
	_bob.tween_property(_body, "position:y", 0.0, 1.3).set_trans(Tween.TRANS_SINE)
	set_selected(_selected)


func _make_body() -> Control:
	var holder := Control.new()
	holder.size = SEAT_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := LobbyArt.pose(hero_id)
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2((SEAT_SIZE.x - SPRITE_BOX.x) * 0.5, 0)
		pic.size = SPRITE_BOX
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(pic)
	else:
		# The 2D cut-out rig is gone (3D rewrite); a plain colour block until Plan 3.
		var block := ColorRect.new()
		block.color = Db.hex_color(str(Db.hero_def(hero_id).get("color", "#777777")))
		block.size = Vector2(90, 180)
		block.position = Vector2((SEAT_SIZE.x - 90.0) * 0.5, 35)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(block)
	return holder


func _make_marker() -> Control:
	var m := Control.new()
	m.size = Vector2(56, 52)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := UiKit.panel(UiKit.ACCENT, 12, 6)
	pill.size = Vector2(56, 34)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.label("P1", 24, UiKit.BG, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(l)
	m.add_child(pill)
	m.add_child(PlaceholderArt.poly(PackedVector2Array([
		Vector2(18, 33), Vector2(38, 33), Vector2(28, 48)]), UiKit.ACCENT))
	return m


func set_selected(on: bool) -> void:
	_selected = on
	_glow.visible = on
	_marker.visible = on
	if _hop != null:
		_hop.kill()
	_marker.position.y = -34.0
	if on and is_inside_tree():
		_hop = create_tween().set_loops()
		_hop.tween_property(_marker, "position:y", -42.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hop.tween_property(_marker, "position:y", -34.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_body.modulate = Color.WHITE if on else Color(0.82, 0.82, 0.9)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(hero_id)
		accept_event()


class _LogDraw extends Control:
	func _draw() -> void:
		LobbyArt.draw_log(self, Rect2(Vector2.ZERO, size))
