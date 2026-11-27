class_name HUD3D
extends CanvasLayer
## 3D HUD: quarter-filled hearts, stamina ring by the hero (with Teks's focus bar under it),
## the tool chip under the hearts (Nene's ammo, Teks's spell and cost, Totoy's lid), locked
## enemy hp bar, interact prompt, aim cross, toasts and a one-line objective. Everything is
## drawn in one Control; Level calls setup() and set_objective().

const HEART_SIZE := 34.0
const HEART_GAP := 8.0
const HEART_FULL := Color("#d9453b")
const HEART_EMPTY := Color(0.1, 0.07, 0.07, 0.65)
const CHEST := Vector3(0, 1.2, 0)
const FOCUS_COLOR := Color("#6b3fa0")
const FOCUS_FLASH := 0.12  ## one white flash; two of them, FOCUS_FLASH apart
const CHIP_DIM := Color(0.6, 0.6, 0.6, 0.6)

var _hero: Hero
var _lock_on: LockOn
var _camera: Camera3D
var _objective := ""
var _toast := ""
var _toast_t := 0.0
## "kbd", "pad" or "touch".
var _device := "kbd"
var _canvas: Control
var _heart: PackedVector2Array
var _focus_flash_t := -1.0


func _init() -> void:
	layer = 10


func _ready() -> void:
	_heart = _heart_polygon()
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)


func setup(hero, lock_on, camera: Camera3D) -> void:
	_hero = hero
	_lock_on = lock_on
	_camera = camera
	if _hero != null and _hero.kit != null and _hero.kit.has_signal("focus_short"):
		_hero.kit.connect("focus_short", _on_focus_short)


func _on_focus_short(_spell: String) -> void:
	_focus_flash_t = 0.0


## True while the focus bar is drawn white (two flashes after a short cast).
func focus_flashing() -> bool:
	var t := _focus_flash_t
	return t >= 0.0 and (t < FOCUS_FLASH or (t >= 2.0 * FOCUS_FLASH and t < 3.0 * FOCUS_FLASH))


## The tool chip: Nene's ammo, Teks's spell and its focus cost, or Totoy's "Lid".
func tool_text() -> String:
	if _hero == null or not is_instance_valid(_hero) or _hero.kit == null:
		return ""
	var k: Node = _hero.kit
	if k is NeneKit:
		return (k as NeneKit).current_ammo().capitalize()
	if k is TeksKit:
		var tk := k as TeksKit
		return "%s %d" % [tk.current_spell().capitalize(), int(tk.spell_cost(tk.current_spell()))]
	if k is TotoyKit:
		return "Lid"
	return ""


## The chip is greyed while Totoy's lid is out.
func tool_dimmed() -> bool:
	return _hero != null and is_instance_valid(_hero) and _hero.kit is TotoyKit \
			and (_hero.kit as TotoyKit).lid_out()


## Interact prompt text for `t`: its prompt(), else "Push" for a block, else "Use".
static func prompt_for(t: Variant) -> String:
	if t == null or not is_instance_valid(t):
		return "Use"
	if (t as Object).has_method("prompt"):
		return str((t as Object).call("prompt"))
	if t is PushableBlock:
		return "Push"
	return "Use"


func set_objective(text: String) -> void:
	_objective = text


## Shows a one-line message for `seconds` (e.g. "Found: Nene Tirador extra").
func toast(text: String, seconds := 2.0) -> void:
	_toast = text
	_toast_t = seconds


func toast_text() -> String:
	return _toast if _toast_t > 0.0 else ""


func _process(delta: float) -> void:
	_toast_t = maxf(0.0, _toast_t - delta)
	if _focus_flash_t >= 0.0:
		_focus_flash_t += delta
		if _focus_flash_t >= 3.0 * FOCUS_FLASH:
			_focus_flash_t = -1.0
	if _canvas != null:
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_device = "touch"
	elif event is InputEventJoypadButton:
		_device = "pad"
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		_device = "pad"
	elif event is InputEventMouseButton and _device == "touch":
		pass  # emulated from a finger
	elif event is InputEventKey or event is InputEventMouseButton \
			or (event is InputEventMouseMotion and _device == "pad"):
		_device = "kbd"


static func _heart_polygon() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 36
	for i in n:
		var t := TAU * float(i) / float(n)
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(Vector2(x, y) / 34.0)  # roughly -0.47..0.47 wide, -0.45..0.5 tall
	return pts


func _font() -> Font:
	return UiKit.font() if UiKit.font() != null else ThemeDB.fallback_font


func _draw_hud() -> void:
	var size := _canvas.size
	if _hero != null and is_instance_valid(_hero):
		_draw_hearts(_hero.vitals)
		_draw_stamina(_hero.vitals)
		_draw_focus(_hero.vitals)
		_draw_tool_chip(_hero.vitals)
		_draw_prompt(size)
		if _hero.is_aiming():
			_draw_cross(size * 0.5)
	_draw_lock_bar()
	if _objective != "":
		_canvas.draw_string(_font(), Vector2(0, 44), _objective, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, 26, UiKit.TEXT)
	if _toast_t > 0.0:
		_canvas.draw_string(_font(), Vector2(0, 96), _toast, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, 30, UiKit.ACCENT)


func _draw_hearts(v: Vitals) -> void:
	var count := int(ceil(float(v.max_quarters) / 4.0))
	for i in count:
		var center := Vector2(28.0 + HEART_SIZE * 0.5 + i * (HEART_SIZE + HEART_GAP), 34.0)
		var poly := PackedVector2Array()
		for p in _heart:
			poly.append(center + p * HEART_SIZE)
		_canvas.draw_colored_polygon(poly, HEART_EMPTY)
		var q := clampi(v.quarters - i * 4, 0, 4)
		if q >= 4:
			_canvas.draw_colored_polygon(poly, HEART_FULL)
		elif q > 0:
			var w := HEART_SIZE * float(q) / 4.0
			var clip := PackedVector2Array([
				Vector2(center.x - HEART_SIZE * 0.5, center.y - HEART_SIZE),
				Vector2(center.x - HEART_SIZE * 0.5 + w, center.y - HEART_SIZE),
				Vector2(center.x - HEART_SIZE * 0.5 + w, center.y + HEART_SIZE),
				Vector2(center.x - HEART_SIZE * 0.5, center.y + HEART_SIZE)])
			for part in Geometry2D.intersect_polygons(poly, clip):
				_canvas.draw_colored_polygon(part, HEART_FULL)
		_canvas.draw_polyline(_closed(poly), Color(0, 0, 0, 0.7), 2.0)


static func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var out := poly.duplicate()
	out.append(poly[0])
	return out


func _draw_stamina(v: Vitals) -> void:
	if _camera == null or v.stamina >= v.stamina_max:
		return
	var wp := _hero.global_position + CHEST
	if _camera.is_position_behind(wp):
		return
	var c := _camera.unproject_position(wp) + Vector2(40, 0)
	var f := clampf(v.stamina / maxf(1.0, v.stamina_max), 0.0, 1.0)
	_canvas.draw_arc(c, 14.0, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 6.0)
	_canvas.draw_arc(c, 14.0, -PI / 2.0, -PI / 2.0 + TAU * f, 32, Color("#7fd16a"), 4.0)


## Teks's focus: a purple bar just under where the stamina ring sits, always shown for him.
func _draw_focus(v: Vitals) -> void:
	if v.focus == null or _camera == null:
		return
	var wp := _hero.global_position + CHEST
	if _camera.is_position_behind(wp):
		return
	var c := _camera.unproject_position(wp) + Vector2(40, 24)
	var r := Rect2(c - Vector2(22, 3), Vector2(44, 6))
	var f := clampf(v.focus.value / maxf(1.0, v.focus.max_value), 0.0, 1.0)
	_canvas.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
	_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)),
			Color.WHITE if focus_flashing() else FOCUS_COLOR)


## Small chip under the hearts, at their left edge.
func _draw_tool_chip(v: Vitals) -> void:
	var text := tool_text()
	if text == "":
		return
	var at := Vector2(28.0, 34.0 + HEART_SIZE * 0.5 + 10.0)
	var r := Rect2(at, Vector2(132, 30))
	_canvas.draw_rect(r, Color(0, 0, 0, 0.45))
	var col := CHIP_DIM if tool_dimmed() else UiKit.TEXT
	if v.focus != null and _hero.kit is TeksKit:
		var tk := _hero.kit as TeksKit
		if not v.focus.can_spend(tk.spell_cost(tk.current_spell())):
			col = UiKit.MUTED
	_canvas.draw_string(_font(), r.position + Vector2(10, 22), text, HORIZONTAL_ALIGNMENT_LEFT,
			r.size.x - 20, 20, col)


## Aim / cast reticle: a centre cross while aiming.
func _draw_cross(c: Vector2) -> void:
	var col := Color(1, 1, 1, 0.85)
	_canvas.draw_line(c - Vector2(12, 0), c - Vector2(4, 0), col, 2.0)
	_canvas.draw_line(c + Vector2(4, 0), c + Vector2(12, 0), col, 2.0)
	_canvas.draw_line(c - Vector2(0, 12), c - Vector2(0, 4), col, 2.0)
	_canvas.draw_line(c + Vector2(0, 4), c + Vector2(0, 12), col, 2.0)


func _draw_lock_bar() -> void:
	if _lock_on == null or _camera == null:
		return
	var t = _lock_on.target
	if t == null or not is_instance_valid(t) or not ("hp" in t) or not t.has_method("lock_point"):
		return
	var wp: Vector3 = t.lock_point()
	if _camera.is_position_behind(wp):
		return
	var max_hp := 1
	if "max_hp" in t:
		max_hp = maxi(1, int(t.get("max_hp")))  # e.g. the spirit nest
	else:
		max_hp = maxi(1, int(Db.enemy(str(t.get("kind"))).get("hp", 1)))
	var f := clampf(float(t.get("hp")) / float(max_hp), 0.0, 1.0)
	var c := _camera.unproject_position(wp) + Vector2(0, 46)
	var r := Rect2(c - Vector2(36, 4), Vector2(72, 8))
	_canvas.draw_rect(r.grow(2), Color(0, 0, 0, 0.7))
	_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), UiKit.DANGER)


func _draw_prompt(size: Vector2) -> void:
	if _device == "touch" or _hero.interact_target == null:
		return
	var key := "A" if _device == "pad" else "E"
	var what := prompt_for(_hero.interact_target)
	_canvas.draw_string(_font(), Vector2(0, size.y - 70), "[%s]  %s" % [key, what],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, UiKit.TEXT)
