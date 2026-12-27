class_name HUD3D
extends CanvasLayer
## 3D HUD, in the ink-and-brush look: the hero's face beside quarter-filled hearts (lost ones
## flash and shake; at one heart or less they pulse with a soft red screen edge), stamina ring by
## the hero (with Teks's focus bar under it), the tool chip under the hearts (Nene's ammo, Teks's
## spell and cost, Totoy's lid), hp bars over the enemies (EnemyBars), an edge arrow for wind-ups
## off screen (WindupArrows), interact prompt, aim cross, up to three stacked toasts, the
## objective on a brush plate with its compass strip, the quick slot chips, a boss bar, and
## floating damage numbers (when settings.damage_numbers is on). Nearly everything is drawn in one
## Control; Level calls setup(), set_objective(), set_compass_target(), set_quick(), show_boss().

const HEART_SIZE := 34.0
const HEART_GAP := 8.0
const HEART_FULL := Color("#d9453b")
const HEART_EMPTY := Color(0.1, 0.07, 0.07, 0.75)
const HEARTS_X := 96.0
const HEARTS_PER_ROW := 8
const PORTRAIT_SIZE := 72
const LOSS_TIME := 0.6
## At or under this many quarters (one heart) the hearts pulse.
const LOW_QUARTERS := 4
const LOW_EDGE := 0.42
## Red only right at the border: this one stays up, unlike the hurt flash.
const LOW_EDGE_SHADER := """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 d = abs(UV - vec2(0.5)) * 2.0;
	float edge = max(pow(d.x, 7.0), pow(d.y, 6.0));
	COLOR = vec4(0.8, 0.05, 0.06, edge * strength);
}
"""
## Drawn icons are kept: a texture let go right after a draw call shows as a white square.
static var _icons: Dictionary = {}
const TOAST_MAX := 3
const TOAST_TOP := 100.0
const TOAST_STEP := 44.0
const HEAVY_GOLD := Color("#ffb52e")
const CHEST := Vector3(0, 1.2, 0)
const FOCUS_COLOR := Color("#9a63dd")
const FOCUS_FLASH := 0.12  ## one white flash; two of them, FOCUS_FLASH apart
const CHIP_DIM := Color(0.6, 0.6, 0.6, 0.6)
const QUICK_COLORS := {"rice_cake": Color("#f2efe6"), "kakanin": Color("#a0629c"),
		"ward_salt": Color("#9fd8ff"), "lantern_oil": Color("#e0a526"), "spirit_lantern": Color("#9fe8ff")}
const BOSS_W := 520.0
const NUMBER_RISE := 0.8
const NUMBER_TIME := 0.7
const NUMBER_SIDE := 84.0
const NUMBER_GROUP := "damage_number"

var _hero: Hero
var _lock_on: LockOn
var _camera: Camera3D
var _objective := ""
## The messages on screen, oldest first: [{text, t (seconds left), age, count}].
var _toasts: Array[Dictionary] = []
## Where the toast stack starts; the tutorial panel pushes it down while it shows.
var toast_top := TOAST_TOP
var bars := EnemyBars.new()
var _boss_trail: EnemyBars.Strip = null
var _portrait: Control = null
var _portrait_id := ""
var _low_edge: ColorRect = null
var _last_beat := 1.0
var _last_quarters := -1
var _loss_from := 0
var _loss_to := 0
var _loss_t := 0.0
var _plates: Dictionary = {}  # brush style -> StyleBox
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
	if TouchControls3D.starts_in_touch_mode():
		_device = "touch"
	_add_low_edge()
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


## "kbd", "pad" or "touch": what the player used last.
func device() -> String:
	return _device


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
	if node != _boss or _boss_trail == null:
		_boss_trail = EnemyBars.Strip.new(EnemyBars.hp_frac(node) if node != null and "hp" in node else 1.0)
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


## To the right of the enemy's bar, which would cover the number (NUMBER_SIDE px at any
## distance), a little scattered so a quick chain stays readable.
static func _beside_bar(at_node: Node, pos: Vector3) -> Vector3:
	var out := Vector3.UP * randf_range(-0.15, 0.2)
	var cam := at_node.get_viewport().get_camera_3d()
	if cam == null:
		return out
	var m_per_px := 2.0 * cam.global_position.distance_to(pos) * tan(deg_to_rad(cam.fov) * 0.5) \
			/ maxf(1.0, at_node.get_viewport().get_visible_rect().size.y)
	return out + cam.global_transform.basis.x * m_per_px * NUMBER_SIDE * randf_range(0.9, 1.2)


## The boss bar's strip (null before the first boss).
func boss_trail() -> EnemyBars.Strip:
	return _boss_trail


## A floating damage number (bigger and gold for a `heavy` hit) at `pos` (rises NUMBER_RISE m and fades over NUMBER_TIME s), added
## to the running Level (else `at_node`'s parent). Null when settings.damage_numbers is off.
static func damage_number(at_node: Node, pos: Vector3, amount: int,
		heavy := false) -> Label3D:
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
	l.font_size = 104 if heavy else 60
	l.outline_size = 26 if heavy else 16
	l.modulate = HEAVY_GOLD if heavy else Color("#fff3dc")
	l.outline_modulate = UiKit.INK
	if UiKit.font() != null:
		l.font = UiKit.font()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.add_to_group(NUMBER_GROUP)
	holder.add_child(l)
	pos += _beside_bar(at_node, pos)
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3.UP * NUMBER_RISE, NUMBER_TIME)
	tw.tween_property(l, "modulate:a", 0.0, NUMBER_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "outline_modulate:a", 0.0, NUMBER_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(l.queue_free)
	return l


## Shows a one-line message for `seconds` (e.g. "Found: Nene Tirador extra") under any already
## up; past TOAST_MAX the oldest goes. A repeat of the newest one counts up ("x2") instead.
func toast(text: String, seconds := 2.0) -> void:
	if text == "":
		return
	if not _toasts.is_empty() and str(_toasts.back().text) == text:
		var last: Dictionary = _toasts.back()
		last.t = maxf(float(last.t), seconds)
		last.count = int(last.count) + 1
		return
	_toasts.append({"text": text, "t": seconds, "age": 0.0, "count": 1})
	while _toasts.size() > TOAST_MAX:
		_toasts.pop_front()


## The newest message on screen, or "".
func toast_text() -> String:
	return str(_toasts.back().text) if not _toasts.is_empty() else ""


## Every message on screen, oldest first.
func toast_list() -> PackedStringArray:
	var out := PackedStringArray()
	for t in _toasts:
		out.append(str(t.text))
	return out


func _process(delta: float) -> void:
	for t in _toasts:
		t.t = float(t.t) - delta
		t.age = float(t.age) + delta
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return float(t.t) > 0.0)
	if _focus_flash_t >= 0.0:
		_focus_flash_t += delta
		if _focus_flash_t >= 3.0 * FOCUS_FLASH:
			_focus_flash_t = -1.0
	_tick_hearts(delta)
	if _canvas != null:
		_canvas.queue_redraw()


## Bars are stepped with the physics (their sight checks need the space state).
func _physics_process(delta: float) -> void:
	if not is_inside_tree() or _camera == null or not is_instance_valid(_camera) \
			or _hero == null or not is_instance_valid(_hero):
		return
	var boss := boss_node()
	if boss != null and _boss_trail != null:
		_boss_trail.update(EnemyBars.hp_frac(boss), delta)
	var target: Variant = _lock_on.target if _lock_on != null and is_instance_valid(_lock_on) else null
	bars.tick(delta, get_tree().get_nodes_in_group("enemies"), target, boss, _hero.global_position,
			str(SaveGame.setting("enemy_bars", "combat")), in_sight)


## Nothing solid between the camera and `n`'s body (its own collider doesn't count).
func in_sight(n: Node3D) -> bool:
	if _camera == null or not _camera.is_inside_tree():
		return true
	var to: Vector3 = n.call("lock_point") if n.has_method("lock_point") else n.global_position
	var q := PhysicsRayQueryParameters3D.create(_camera.global_position, to, LockOn.MASK_WORLD)
	if n is CollisionObject3D:
		q.exclude = [(n as CollisionObject3D).get_rid()]
	return _camera.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- hearts: portrait, loss, low health --------------------------------------------------------

func _tick_hearts(delta: float) -> void:
	_loss_t = maxf(0.0, _loss_t - delta)
	if _hero == null or not is_instance_valid(_hero):
		return
	if _hero.hero_id != _portrait_id:
		_set_portrait(_hero.hero_id)
	var q := _hero.vitals.quarters
	if _last_quarters >= 0 and q < _last_quarters:
		_loss_from = maxi(_last_quarters, _loss_from) if _loss_t > 0.0 else _last_quarters
		_loss_to = q
		_loss_t = LOSS_TIME
	_last_quarters = q
	if _low_edge != null:
		_low_edge.visible = low_health()
		if _low_edge.visible:
			var b := _beat()
			if b > 0.6 and _last_beat <= 0.6 and not get_tree().paused:
				Audio.sfx("heart", 1.0, 0.02, -3.0)
			_last_beat = b
			(_low_edge.material as ShaderMaterial).set_shader_parameter("strength", LOW_EDGE * (0.7 + 0.5 * _beat()))


func _set_portrait(id: String) -> void:
	_portrait_id = id
	if _portrait != null:
		_portrait.queue_free()
		_portrait = null
	if id == "":
		return
	_portrait = UiKit.portrait(id, PORTRAIT_SIZE)
	_portrait.name = "Portrait"
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.position = Vector2(16, 10)
	_portrait.size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	add_child(_portrait)


func portrait_id() -> String:
	return _portrait_id if _portrait != null else ""


## True while hearts just lost flash and shake.
func losing_hearts() -> bool:
	return _loss_t > 0.0


## One heart or less left (and settings.low_health_pulse on): the hearts pulse, the edge reddens.
func low_health() -> bool:
	if _hero == null or not is_instance_valid(_hero) or not bool(SaveGame.setting("low_health_pulse", true)):
		return false
	return _hero.vitals.quarters > 0 and _hero.vitals.quarters <= LOW_QUARTERS


## 0..1, a heartbeat about once a second.
func _beat() -> float:
	return pow(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0065), 2.0)


func _add_low_edge() -> void:
	_low_edge = ColorRect.new()
	_low_edge.name = "LowHealthEdge"
	_low_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = LOW_EDGE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	_low_edge.material = m
	_low_edge.visible = false
	add_child(_low_edge)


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


## Text with the ink outline every HUD word wears.
func _text(at: Vector2, text: String, fs: int, col := UiKit.TEXT, width := -1.0,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_canvas.draw_string_outline(_font(), at, text, align, width, fs, maxi(5, roundi(fs * 0.32)), Color(UiKit.INK, col.a))
	_canvas.draw_string(_font(), at, text, align, width, fs, col)


func _text_w(text: String, fs: int) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## A brush stroke behind `r` (a plain ink box when the art is missing).
func _plate(style: String, r: Rect2, alpha := 1.0) -> void:
	if not _plates.has(style):
		var b := UiKit.brush(style)
		_plates[style] = b if b.texture != null else UiKit.box(Color(UiKit.INK, 0.8), 8, 0, Color.TRANSPARENT, 0)
	var s: StyleBox = _plates[style]
	if s is StyleBoxTexture:
		(s as StyleBoxTexture).modulate_color = Color(1, 1, 1, alpha)
	_canvas.draw_style_box(s, r)


func _draw_hud() -> void:
	var size := _canvas.size
	var hero_ok := _hero != null and is_instance_valid(_hero)
	bars.draw(_canvas, _camera, _font())
	if hero_ok and is_inside_tree():
		WindupArrows.draw(_canvas, _camera, get_tree().get_nodes_in_group("enemies"),
				_hero.global_position, _device == "touch")
	if hero_ok:
		_draw_hearts(_hero.vitals)
		_draw_stamina(_hero.vitals)
		_draw_focus(_hero.vitals)
		_draw_tool_chip(_hero.vitals)
		_draw_prompt(size)
		if _hero.is_aiming():
			_draw_cross(size * 0.5)
	_draw_boss_bar(size)
	_draw_quick(size)
	_draw_objective(size)
	_draw_compass(size)
	_draw_toasts(size)


## The objective on its brush plate, kept clear of the hearts (it shrinks, then it is cut).
func _draw_objective(size: Vector2) -> void:
	if _objective == "":
		return
	var room := maxf(240.0, size.x - 2.0 * (hearts_end() + 16.0))
	var fs := 25
	while fs > 17 and _text_w(_objective, fs) + 76.0 > room:
		fs -= 1
	var w := minf(maxf(_text_w(_objective, fs) + 76.0, 200.0), room)
	var r := Rect2((size.x - w) * 0.5, 8.0, w, 50.0)
	_plate("red", r)
	_text(Vector2(r.position.x + 20.0, r.get_center().y + fs * 0.34), _objective, fs, UiKit.TEXT,
			w - 40.0, HORIZONTAL_ALIGNMENT_CENTER)


## The right end of the heart row.
func hearts_end() -> float:
	var n := 3
	if _hero != null and is_instance_valid(_hero):
		n = int(ceil(float(_hero.vitals.max_quarters) / 4.0))
	return HEARTS_X + mini(n, HEARTS_PER_ROW) * (HEART_SIZE + HEART_GAP)


func _draw_toasts(size: Vector2) -> void:
	var y := toast_top
	for t in _toasts:
		var a := clampf(float(t.t) / 0.25, 0.0, 1.0)
		var drop := (1.0 - clampf(float(t.age) / 0.12, 0.0, 1.0)) * -14.0
		var text := str(t.text) + ("  x%d" % int(t.count) if int(t.count) > 1 else "")
		var fs := 23
		var w := maxf(_text_w(text, fs) + 72.0, 150.0)
		var r := Rect2((size.x - w) * 0.5, y + drop, w, 40.0)
		_plate("ink", r, a * 0.92)
		_text(Vector2(r.position.x, r.get_center().y + fs * 0.34), text, fs, Color(UiKit.ACCENT, a), w,
				HORIZONTAL_ALIGNMENT_CENTER)
		y += TOAST_STEP


func _draw_hearts(v: Vitals) -> void:
	var count := int(ceil(float(v.max_quarters) / 4.0))
	var beat := 1.0 + (0.14 * _beat() if low_health() else 0.0)
	for i in count:
		var center := _heart_center(i)
		var hit := _loss_t > 0.0 and i * 4 < _loss_from and (i + 1) * 4 > _loss_to
		if hit:
			center.x += sin(_loss_t * 70.0) * 5.0 * (_loss_t / LOSS_TIME)
		var poly := PackedVector2Array()
		for p in _heart:
			poly.append(center + p * HEART_SIZE * beat)
		_canvas.draw_polyline(_closed(poly), UiKit.INK, 7.0, true)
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
		if hit:
			# White over what was just lost, fading.
			_canvas.draw_colored_polygon(poly, Color(1, 1, 1, 0.9 * _loss_t / LOSS_TIME))


func _heart_center(i: int) -> Vector2:
	return Vector2(HEARTS_X + HEART_SIZE * 0.5 + (i % HEARTS_PER_ROW) * (HEART_SIZE + HEART_GAP),
			32.0 + int(i / float(HEARTS_PER_ROW)) * (HEART_SIZE + 4.0))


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
	var wp := _hero.get_global_transform_interpolated().origin + CHEST
	if _camera.is_position_behind(wp):
		return
	var c := _camera.unproject_position(wp) + Vector2(40, 0)
	var f := clampf(v.stamina / maxf(1.0, v.stamina_max), 0.0, 1.0)
	_canvas.draw_arc(c, 15.0, 0.0, TAU, 32, UiKit.INK, 11.0, true)
	_canvas.draw_arc(c, 15.0, 0.0, TAU, 32, Color(0.25, 0.2, 0.2), 5.0, true)
	# Too little left to dodge: the ring turns ember.
	var col := Color("#8be06f") if v.stamina >= Hero.DODGE_COST else Color("#ff8a3c")
	if f > 0.0:
		_canvas.draw_arc(c, 15.0, -PI / 2.0, -PI / 2.0 + TAU * f, 32, col, 5.0, true)


## Teks's focus: a purple bar just under where the stamina ring sits, always shown for him.
func _draw_focus(v: Vitals) -> void:
	# An opening talk pauses the first frame, before the camera settles: drawn then, the bar would
	# hang in the wrong place till the talk ends.
	if v.focus == null or _camera == null or get_tree().paused:
		return
	var wp := _hero.get_global_transform_interpolated().origin + CHEST
	if _camera.is_position_behind(wp):
		return
	var c := _camera.unproject_position(wp) + Vector2(40, 24)
	var r := Rect2(c - Vector2(24, 0), Vector2(48, 8))
	var f := clampf(v.focus.value / maxf(1.0, v.focus.max_value), 0.0, 1.0)
	_canvas.draw_rect(r.grow(3), UiKit.INK)
	_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)),
			Color.WHITE if focus_flashing() else FOCUS_COLOR)


## UiKit.icon(), kept alive for draw calls (the touch buttons use it too).
static func icon_tex(id: String) -> Texture2D:
	if id == "":
		return null
	if not _icons.has(id):
		_icons[id] = UiKit.icon(id)
	return _icons[id]


## The icon of the hero's tool.
func tool_icon() -> String:
	if _hero == null or not is_instance_valid(_hero):
		return ""
	if _hero.kit is NeneKit:
		return "slingshot"
	if _hero.kit is TeksKit:
		return "reveal" if (_hero.kit as TeksKit).current_spell() == "reveal" else "card"
	return "lid" if _hero.kit is TotoyKit else ""


## Small brush chip under the hearts: the tool's icon and name.
func _draw_tool_chip(v: Vitals) -> void:
	var text := tool_text()
	if text == "":
		return
	var rows := ceili(ceilf(float(v.max_quarters) / 4.0) / HEARTS_PER_ROW)
	var r := Rect2(HEARTS_X - 6.0, 54.0 + (rows - 1) * (HEART_SIZE + 4.0), _text_w(text, 20) + 78.0, 36.0)
	r.size.x = maxf(r.size.x, 124.0)
	_plate("ink", r.grow_individual(26.0, 0.0, 0.0, 0.0))  # its ragged end tucks behind the face
	var col := CHIP_DIM if tool_dimmed() else UiKit.TEXT
	if v.focus != null and _hero.kit is TeksKit:
		var tk := _hero.kit as TeksKit
		if not v.focus.can_spend(tk.spell_cost(tk.current_spell())):
			col = UiKit.MUTED
	var tex := icon_tex(tool_icon())
	if tex != null:
		_canvas.draw_texture_rect(tex, Rect2(r.position + Vector2(18, 5), Vector2(26, 26)), false,
				Color(1, 1, 1, 1.0 if col == UiKit.TEXT else 0.45))
	_text(r.position + Vector2(50, 25), text, 20, col)


## Aim / cast reticle: a centre cross while aiming.
func _draw_cross(c: Vector2) -> void:
	var kit := _hero.kit as HeroKit
	var col := Color("#ffd23f") if kit != null and kit.aim_on_target() else Color(1, 1, 1, 0.85)
	_canvas.draw_line(c - Vector2(12, 0), c - Vector2(4, 0), col, 2.0)
	_canvas.draw_line(c + Vector2(4, 0), c + Vector2(12, 0), col, 2.0)
	_canvas.draw_line(c - Vector2(0, 12), c - Vector2(0, 4), col, 2.0)
	_canvas.draw_line(c + Vector2(0, 4), c + Vector2(0, 12), col, 2.0)


func _draw_prompt(size: Vector2) -> void:
	if _device == "touch" or _hero.interact_target == null:
		return
	var key := Tutorial.key_name("interact", _device)
	var what := prompt_for(_hero.interact_target, _hero)
	var col := UiKit.TEXT if prompt_enabled_for(_hero.interact_target, _hero) else UiKit.MUTED
	var text := "[%s]  %s" % [key, what]
	var w := _text_w(text, 26) + 84.0
	var r := Rect2((size.x - w) * 0.5, size.y - 92.0, w, 50.0)
	_plate("gold", r)
	_text(Vector2(r.position.x, r.get_center().y + 9.0), text, 26, col, w, HORIZONTAL_ALIGNMENT_CENTER)


## The compass strip under the objective line: an arrow toward the current objective marker.
func _draw_compass(size: Vector2) -> void:
	if not _compass_on or _camera == null or _hero == null or not is_instance_valid(_hero):
		return
	var w := Compass.WIDTH
	var r := Rect2(Vector2((size.x - w) * 0.5, 66.0), Vector2(w, 9.0))
	_canvas.draw_rect(r.grow(3.0), UiKit.INK)
	_canvas.draw_rect(r, Color("#3a2227"))
	for i in 5:
		var tx := r.position.x + w * float(i) / 4.0
		var tall := 3.0 if i == 2 else 0.0
		_canvas.draw_line(Vector2(tx, r.position.y - tall), Vector2(tx, r.end.y + tall), Color(UiKit.EMBER, 0.9), 2.0)
	var fwd := -_camera.global_transform.basis.z
	var b := Compass.bearing(fwd, _hero.global_position, _compass_target)
	var x := r.get_center().x + Compass.offset(b, w)
	var y := r.position.y - 3.0
	var tri := PackedVector2Array([Vector2(x, y), Vector2(x + 10.0, y + 19.0), Vector2(x, y + 14.0),
			Vector2(x - 10.0, y + 19.0)])
	_canvas.draw_polyline(_closed(tri), UiKit.INK, 7.0, true)
	_canvas.draw_colored_polygon(tri, UiKit.ACCENT)


## Where quick entry `i` is drawn: on its touch button, else in the bottom right corner.
func quick_chip_rect(size: Vector2, i: int) -> Rect2:
	if _device == "touch":
		return TouchControls3D.quick_rect(size, i)
	var s := TouchControls3D.QUICK_SIZE
	return Rect2(size.x - 28.0 - s - i * (s + 14.0), size.y - 28.0 - s, s, s)


## An empty slot's ring only means something where it can be tapped.
func quick_chip_shown(e: Dictionary) -> bool:
	return _device == "touch" or bool(e.get("lantern", false)) or str(e.get("id", "")) != ""


## Quick slot chips: an icon with the item's initial and its count, above the Skill button.
func _draw_quick(size: Vector2) -> void:
	for i in _quick.size():
		var e: Dictionary = _quick[i]
		if not quick_chip_shown(e):
			continue
		var r := quick_chip_rect(size, i)
		var c := r.get_center()
		var id := str(e.get("id", ""))
		var n := int(e.get("count", 0))
		var col: Color = QUICK_COLORS.get(id, UiKit.MUTED)
		if id == "":
			_canvas.draw_arc(c, r.size.x * 0.5 - 3.0, 0.0, TAU, 32, Color(UiKit.INK, 0.5), 6.0, true)
			_canvas.draw_arc(c, r.size.x * 0.5 - 4.0, 0.0, TAU, 32, Color(UiKit.EMBER, 0.6), 2.0, true)
			continue
		_canvas.draw_circle(c, r.size.x * 0.5, UiKit.INK)
		_canvas.draw_circle(c, r.size.x * 0.5 - 4.0, UiKit.PANEL_LIGHT)
		if bool(e.get("lantern", false)):
			# The Spirit Lantern: a fixed entry (no count), dimmed while it cools down.
			var ready := bool(e.get("ready", true))
			_canvas.draw_circle(c, r.size.x * 0.32, col if ready else col.darkened(0.65))
			_canvas.draw_string(_font(), c + Vector2(-r.size.x * 0.5, 8.0), "L",
					HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, UiKit.BG)
			_draw_quick_key(r, 2)
			continue
		_canvas.draw_circle(c, r.size.x * 0.32, col if n > 0 else col.darkened(0.6))
		_canvas.draw_string(_font(), c + Vector2(-r.size.x * 0.5, 8.0), str(e.get("name", id)).substr(0, 1),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, UiKit.BG)
		_text(r.position + Vector2(r.size.x - 22.0, r.size.y), "x%d" % n, 19)
		_draw_quick_key(r, i)


## The key or pad button of quick entry `i`, over its chip (nothing on touch).
func _draw_quick_key(r: Rect2, i: int) -> void:
	if _device != "touch":
		_text(r.position + Vector2(-20.0, -4.0), Tutorial.key_name("quick_%d" % (i + 1), _device), 17,
				UiKit.MUTED, r.size.x + 40.0, HORIZONTAL_ALIGNMENT_CENTER)


## The boss bar, bottom centre: its name on a brush plate over a wide hp bar with the same
## trailing strip and white hit flash as the enemies' bars.
func _draw_boss_bar(size: Vector2) -> void:
	var b := boss_node()
	if b == null:
		return
	if _boss_trail == null:
		_boss_trail = EnemyBars.Strip.new(EnemyBars.hp_frac(b))
	var r := Rect2(Vector2((size.x - BOSS_W) * 0.5, size.y - 126.0), Vector2(BOSS_W, 18.0))
	var w := _text_w(_boss_name, 25) + 84.0
	_plate("red", Rect2((size.x - w) * 0.5, r.position.y - 50.0, w, 44.0))
	_text(Vector2(0.0, r.position.y - 19.0), _boss_name, 25, UiKit.TEXT, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	EnemyBars.draw_hp(_canvas, r, _boss_trail, 5.0, Color("#c2318f"))
