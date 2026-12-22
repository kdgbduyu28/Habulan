class_name HUD3D
extends CanvasLayer
## 3D HUD: quarter-filled hearts, stamina ring by the hero (with Teks's focus bar under it),
## the tool chip under the hearts (Nene's ammo, Teks's spell and cost, Totoy's lid), locked
## enemy hp bar, interact prompt, aim cross, toasts, the objective line with its compass strip,
## the quick slot chips (bottom right, above Skill), a boss bar, and floating damage numbers
## (when settings.damage_numbers is on). Everything 2D is drawn in one Control; Level calls
## setup(), set_objective(), set_compass_target(), set_quick() and show_boss().

const HEART_SIZE := 34.0
const HEART_GAP := 8.0
const HEART_FULL := Color("#d9453b")
const HEART_EMPTY := Color(0.1, 0.07, 0.07, 0.65)
const CHEST := Vector3(0, 1.2, 0)
const FOCUS_COLOR := Color("#6b3fa0")
const FOCUS_FLASH := 0.12  ## one white flash; two of them, FOCUS_FLASH apart
const CHIP_DIM := Color(0.6, 0.6, 0.6, 0.6)
const QUICK_COLORS := {"rice_cake": Color("#f2efe6"), "kakanin": Color("#a0629c"),
		"ward_salt": Color("#9fd8ff"), "lantern_oil": Color("#e0a526"), "spirit_lantern": Color("#9fe8ff")}
const BOSS_W := 520.0
const NUMBER_RISE := 0.8
const NUMBER_TIME := 0.6
const NUMBER_GROUP := "damage_number"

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
## Where the fill stops for 1, 2 and 3 quarters (x in the unit heart polygon), so each quarter
## covers a quarter of the heart's area (Plan 1 follow-up: equal widths looked uneven).
var _quarter_x: PackedFloat32Array = PackedFloat32Array([-0.25, 0.0, 0.25])
var _compass_on := false
var _compass_target := Vector3.ZERO
## [{id, name, count}] per quick slot.
var _quick: Array = []
var _boss_name := ""
var _boss: Node = null


func _init() -> void:
	layer = 10


func _ready() -> void:
	_heart = _heart_polygon()
	for i in 3:
		_quarter_x[i] = fill_cut_x(_heart, float(i + 1) / 4.0)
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


## Interact prompt text for `t`: its prompt(), else "Use". A block too heavy for `hero` says so.
static func prompt_for(t: Variant, hero: Hero = null) -> String:
	if t == null or not is_instance_valid(t):
		return "Use"
	if t is PushableBlock and not (t as PushableBlock).can_be_pushed_by(hero):
		return "Too heavy: Totoy only"
	if (t as Object).has_method("prompt"):
		return str((t as Object).call("prompt"))
	return "Use"


## False when the target says its prompt is refused for now (an NPC mid-fight) or is a block too
## heavy for `hero`: drawn greyed.
static func prompt_enabled_for(t: Variant, hero: Hero = null) -> bool:
	if t == null or not is_instance_valid(t):
		return true
	if t is PushableBlock:
		return (t as PushableBlock).can_be_pushed_by(hero)
	if (t as Object).has_method("prompt_enabled"):
		return bool((t as Object).call("prompt_enabled"))
	return true


func set_objective(text: String) -> void:
	_objective = text


func objective_text() -> String:
	return _objective


## The compass arrow points at `pos` while `on`.
func set_compass_target(pos: Vector3, on := true) -> void:
	_compass_target = pos
	_compass_on = on


func compass_target() -> Variant:
	return _compass_target if _compass_on else null


## The quick slot chips: [{id, name, count}] per slot (id "" = empty).
func set_quick(slots: Array) -> void:
	_quick = slots.duplicate(true)


func quick_slots() -> Array:
	return _quick


## Shows a boss bar for `node` (it has hp and max_hp) until it dies or hide_boss().
func show_boss(boss_name: String, node: Node) -> void:
	_boss_name = boss_name
	_boss = node


func hide_boss() -> void:
	_boss = null
	_boss_name = ""


## The node the boss bar follows, or null (none, freed or dead).
func boss_node() -> Node:
	if _boss == null or not is_instance_valid(_boss):
		return null
	if "hp" in _boss and int(_boss.get("hp")) <= 0:
		return null
	if _boss.has_method("is_alive") and not bool(_boss.call("is_alive")):
		return null
	return _boss


## A floating damage number at `pos` (rises NUMBER_RISE m and fades over NUMBER_TIME s), added
## to the running Level (else `at_node`'s parent). Null when settings.damage_numbers is off.
static func damage_number(at_node: Node, pos: Vector3, amount: int) -> Label3D:
	if amount <= 0 or at_node == null or not at_node.is_inside_tree():
		return null
	if not bool(SaveGame.setting("damage_numbers", false)):
		return null
	var holder: Node = at_node.get_tree().get_first_node_in_group("level")
	if holder == null:
		holder = at_node.get_parent()
	if holder == null:
		return null
	var l := Label3D.new()
	l.text = str(amount)
	l.font_size = 48
	l.outline_size = 10
	l.modulate = Color("#ffe07a")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.add_to_group(NUMBER_GROUP)
	holder.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3.UP * NUMBER_RISE, NUMBER_TIME)
	tw.tween_property(l, "modulate:a", 0.0, NUMBER_TIME)
	tw.chain().tween_callback(l.queue_free)
	return l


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
	_draw_boss_bar(size)
	_draw_quick(size)
	if _objective != "":
		_canvas.draw_string(_font(), Vector2(0, 44), _objective, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, 26, UiKit.TEXT)
	_draw_compass(size)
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
			var cut := center.x + _quarter_x[q - 1] * HEART_SIZE
			var clip := PackedVector2Array([
				Vector2(center.x - HEART_SIZE, center.y - HEART_SIZE),
				Vector2(cut, center.y - HEART_SIZE),
				Vector2(cut, center.y + HEART_SIZE),
				Vector2(center.x - HEART_SIZE, center.y + HEART_SIZE)])
			for part in Geometry2D.intersect_polygons(poly, clip):
				_canvas.draw_colored_polygon(part, HEART_FULL)
		_canvas.draw_polyline(_closed(poly), Color(0, 0, 0, 0.7), 2.0)


## The x where a fill from the polygon's left edge covers `frac` of its area (bisection), so
## each quarter fills a quarter of the heart (its sides are narrow, the middle tall).
static func fill_cut_x(poly: PackedVector2Array, frac: float) -> float:
	var lo_x := INF
	var hi_x := -INF
	var lo_y := INF
	var hi_y := -INF
	for p in poly:
		lo_x = minf(lo_x, p.x)
		hi_x = maxf(hi_x, p.x)
		lo_y = minf(lo_y, p.y)
		hi_y = maxf(hi_y, p.y)
	var total := absf(_area(poly))
	if total <= 0.0 or hi_x <= lo_x:
		return lo_x + frac * (hi_x - lo_x)
	var a := lo_x
	var b := hi_x
	for _i in 24:
		var mid := (a + b) * 0.5
		var clip := PackedVector2Array([Vector2(lo_x - 1.0, lo_y - 1.0), Vector2(mid, lo_y - 1.0),
				Vector2(mid, hi_y + 1.0), Vector2(lo_x - 1.0, hi_y + 1.0)])
		var got := 0.0
		for part in Geometry2D.intersect_polygons(poly, clip):
			got += absf(_area(part))
		if got / total < frac:
			a = mid
		else:
			b = mid
	return (a + b) * 0.5


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		s += p.x * q.y - q.x * p.y
	return s * 0.5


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
	var what := prompt_for(_hero.interact_target, _hero)
	var col := UiKit.TEXT if prompt_enabled_for(_hero.interact_target, _hero) else UiKit.MUTED
	_canvas.draw_string(_font(), Vector2(0, size.y - 70), "[%s]  %s" % [key, what],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, col)


## The compass strip under the objective line: an arrow toward the current objective marker.
func _draw_compass(size: Vector2) -> void:
	if not _compass_on or _camera == null or _hero == null or not is_instance_valid(_hero):
		return
	var w := Compass.WIDTH
	var r := Rect2(Vector2((size.x - w) * 0.5, 56.0), Vector2(w, 16.0))
	_canvas.draw_rect(r, Color(0, 0, 0, 0.45))
	_canvas.draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y),
			Color(1, 1, 1, 0.35), 2.0)
	var fwd := -_camera.global_transform.basis.z
	var b := Compass.bearing(fwd, _hero.global_position, _compass_target)
	var x := r.get_center().x + Compass.offset(b, w)
	var tri := PackedVector2Array([Vector2(x, r.position.y + 2.0), Vector2(x - 7.0, r.end.y + 6.0),
			Vector2(x + 7.0, r.end.y + 6.0)])
	_canvas.draw_colored_polygon(tri, UiKit.ACCENT)


## Quick slot chips: an icon with the item's initial and its count, above the Skill button.
func _draw_quick(size: Vector2) -> void:
	for i in _quick.size():
		var e: Dictionary = _quick[i]
		var r := TouchControls3D.quick_rect(size, i)
		var c := r.get_center()
		var id := str(e.get("id", ""))
		var n := int(e.get("count", 0))
		var col: Color = QUICK_COLORS.get(id, UiKit.MUTED)
		_canvas.draw_circle(c, r.size.x * 0.5, Color(0, 0, 0, 0.5))
		if bool(e.get("lantern", false)):
			# The Spirit Lantern: a fixed entry (no count), dimmed while it cools down.
			var ready := bool(e.get("ready", true))
			_canvas.draw_circle(c, r.size.x * 0.32, col if ready else col.darkened(0.65))
			_canvas.draw_string(_font(), c + Vector2(-r.size.x * 0.5, 8.0), "L",
					HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, UiKit.BG)
			_canvas.draw_string(_font(), r.position + Vector2(0.0, -4.0), "3",
					HORIZONTAL_ALIGNMENT_LEFT, 20, 14, UiKit.MUTED)
			continue
		if id == "":
			_canvas.draw_arc(c, r.size.x * 0.5 - 2.0, 0.0, TAU, 32, Color(1, 1, 1, 0.25), 2.0)
			continue
		_canvas.draw_circle(c, r.size.x * 0.32, col if n > 0 else col.darkened(0.6))
		_canvas.draw_string(_font(), c + Vector2(-r.size.x * 0.5, 8.0), str(e.get("name", id)).substr(0, 1),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, UiKit.BG)
		_canvas.draw_string(_font(), r.position + Vector2(r.size.x - 22.0, r.size.y), "x%d" % n,
				HORIZONTAL_ALIGNMENT_LEFT, 40, 18, UiKit.TEXT)
		_canvas.draw_string(_font(), r.position + Vector2(0.0, -4.0), str(i + 1),
				HORIZONTAL_ALIGNMENT_LEFT, 20, 14, UiKit.MUTED)


## The boss bar, bottom centre: its name over a wide hp bar.
func _draw_boss_bar(size: Vector2) -> void:
	var b := boss_node()
	if b == null:
		return
	var max_hp := maxi(1, int(b.get("max_hp"))) if "max_hp" in b else 1
	var f := clampf(float(b.get("hp")) / float(max_hp), 0.0, 1.0)
	var r := Rect2(Vector2((size.x - BOSS_W) * 0.5, size.y - 120.0), Vector2(BOSS_W, 16.0))
	_canvas.draw_string(_font(), Vector2(0.0, r.position.y - 8.0), _boss_name, HORIZONTAL_ALIGNMENT_CENTER,
			size.x, 24, UiKit.TEXT)
	_canvas.draw_rect(r.grow(3), Color(0, 0, 0, 0.7))
	_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color("#a0329b"))
