class_name TouchControls3D
extends CanvasLayer
## On-screen controls for the 3D game: dynamic move stick (left 40%), camera drag (right 60%),
## thumb-arc buttons, the quick slot buttons above Skill and a 64 px pause button top right. Hero input reads `move`, `held`, take_pressed(), take_released() and
## take_cam_delta(). Shown after the first touch, hidden again on keyboard / gamepad input.

signal touch_mode_changed(active: bool)

const STICK_ZONE := 0.4
const STICK_RADIUS := 90.0
const CAM_RAD_PER_PX := 0.006
const LOCK_SWIPE := 60.0
const BUTTON_COLOR := Color(0.1, 0.07, 0.07, 0.45)
const BUTTON_ON := Color(0.88, 0.65, 0.29, 0.6)
const MARGIN := 28.0
const ATTACK_SIZE := 150.0
const QUICK_SIZE := 64.0
const PAUSE_SIZE := 64.0

var move := Vector2.ZERO
## action -> true while held.
var held: Dictionary = {}
var touch_active := false
## Set by Level: a lock target exists (Lock tap becomes lock_next).
var has_lock := false
## Set by Level: show the Interact button.
var interact_visible := false:
	set(v):
		if v == interact_visible:
			return
		if not v and held.has("interact"):
			_router.release_action("interact")
			_release_action("interact")
		interact_visible = v
		_rebuild()
## Guard/Aim and Skill button labels (Level sets them from Hero.kit.button_labels()).
var hero_label := "Guard"
var skill_label := "Skill"
## Set by Level: the interact target's prompt (default "Use").
var interact_label := "Use"
## Set by Level: how many quick slot buttons to show (Upgrades.quick_slots, at most 2).
var quick_count := 1:
	set(v):
		if v == quick_count:
			return
		quick_count = clampi(v, 0, 2)
		_rebuild()

## Set by Level: the quick-row position of the Spirit Lantern button ("quick_3"), -1 hidden.
var lantern_slot := -1:
	set(v):
		if v == lantern_slot:
			return
		lantern_slot = clampi(v, -1, 2)
		_rebuild()

var _router := TouchRouter.new()
var _rects: Dictionary = {}  # button id -> Rect2 (router buttons plus "lock")
var _pressed: Array[String] = []
var _released: Array[String] = []
var _cam := Vector2.ZERO

var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _cam_finger := -1
var _lock_finger := -1
var _lock_start := Vector2.ZERO
var _attack_finger := -1
var _attack_time := 0.0
var _attack_heavy := false
var _canvas: Control


func _init(p_hero_label := "Guard", p_skill_label := "Skill") -> void:
	hero_label = p_hero_label
	skill_label = p_skill_label
	layer = 20


## Takes the per-hero labels: {"guard": ..., "skill": ...}.
func set_labels(d: Dictionary) -> void:
	hero_label = str(d.get("guard", "Guard"))
	skill_label = str(d.get("skill", "Skill"))
	if _canvas != null:
		_canvas.queue_redraw()


func _ready() -> void:
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_ui)
	add_child(_canvas)
	get_viewport().size_changed.connect(_rebuild)
	visible = false
	_rebuild()
	# Phones and tablets (including phone browsers) start with the controls showing, so the
	# player never has to guess that a first tap reveals the D-pad.
	if starts_in_touch_mode():
		_set_touch_active(true)


func active_fingers() -> int:
	var n := _router.active_fingers()
	for f in [_stick_finger, _cam_finger, _lock_finger]:
		if f != -1:
			n += 1
	return n


## Lets go of everything (e.g. on pause or when switching to keyboard); emits releases.
func release_all() -> void:
	for a in _router.release_all():
		if a != "attack":
			_release_action(a)
	if _attack_finger != -1:
		_end_attack(true)
	_stick_finger = -1
	_cam_finger = -1
	_lock_finger = -1
	move = Vector2.ZERO


func take_pressed() -> Array[String]:
	var out: Array[String] = []
	out.append_array(_pressed)
	_pressed.clear()
	return out


func take_released() -> Array[String]:
	var out: Array[String] = []
	out.append_array(_released)
	_released.clear()
	return out


## Radians accumulated since the last call.
func take_cam_delta() -> Vector2:
	var d := _cam
	_cam = Vector2.ZERO
	return d


func _process(delta: float) -> void:
	if _attack_finger != -1 and not _attack_heavy:
		_attack_time += delta
		if PressClassifier.classify(_attack_time) == "heavy":
			_attack_heavy = true
			_fire_press("attack_heavy")
			held["attack_heavy"] = true
	if touch_active:
		_canvas.queue_redraw()


## True on a touch-first device: Android/iOS, or a web build whose browser reports a touch screen.
static func starts_in_touch_mode() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	return OS.has_feature("web") and DisplayServer.is_touchscreen_available()


## Seconds after a touch during which mouse events are ignored: phone browsers send a fake
## mouse click after every tap (device 0, not DEVICE_ID_EMULATION), which used to hide the D-pad.
const SYNTH_MOUSE_GRACE := 0.8
var _last_touch_ms := -100000


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch_ms = Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		_set_touch_active(true)
		var t := event as InputEventScreenTouch
		if t.pressed:
			_on_down(t.index, t.position)
		else:
			_on_up(t.index, t.position, t.canceled)
	elif event is InputEventScreenDrag:
		_set_touch_active(true)
		var d := event as InputEventScreenDrag
		_on_drag(d.index, d.position, d.relative)
	elif event is InputEventKey or event is InputEventJoypadButton:
		_set_touch_active(false)
	elif (event is InputEventMouseMotion or event is InputEventMouseButton) \
			and event.device != InputEvent.DEVICE_ID_EMULATION \
			and Time.get_ticks_msec() - _last_touch_ms > SYNTH_MOUSE_GRACE * 1000.0:
		# A real mouse (hybrid laptop): touch-emulated mouse events carry DEVICE_ID_EMULATION.
		_set_touch_active(false)
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		_set_touch_active(false)


func _set_touch_active(on: bool) -> void:
	if on == touch_active:
		return
	touch_active = on
	visible = on
	if not on:
		release_all()
	touch_mode_changed.emit(on)


func _on_down(index: int, pos: Vector2) -> void:
	var a := _router.press(index, pos)
	if a != "":
		if a == "attack":
			_attack_finger = index
			_attack_time = 0.0
			_attack_heavy = false
		else:
			_fire_press(a)
			held[a] = true
		return
	if _rects.has("lock") and (_rects["lock"] as Rect2).has_point(pos) and _lock_finger == -1:
		_lock_finger = index
		_lock_start = pos
		return
	var size := _view_size()
	if pos.x < size.x * STICK_ZONE:
		if _stick_finger == -1:
			_stick_finger = index
			_stick_origin = pos
			move = Vector2.ZERO
	elif _cam_finger == -1:
		_cam_finger = index


func _on_drag(index: int, pos: Vector2, rel: Vector2) -> void:
	if index == _stick_finger:
		move = ((pos - _stick_origin) / STICK_RADIUS).limit_length(1.0)
	elif index == _cam_finger:
		_cam += rel * CAM_RAD_PER_PX * _cam_sens()
	elif index == _lock_finger:
		pass
	else:
		var a := _router.move(index, pos)
		if a == "attack":
			_end_attack(true)
		elif a != "":
			_release_action(a)


func _on_up(index: int, pos: Vector2, cancel := false) -> void:
	if index == _stick_finger:
		_stick_finger = -1
		move = Vector2.ZERO
	elif index == _cam_finger:
		_cam_finger = -1
	elif index == _lock_finger:
		_lock_finger = -1
		if cancel:
			return
		if pos.y - _lock_start.y >= LOCK_SWIPE:
			_fire_tap("lock_release")
		elif (pos - _lock_start).length() < LOCK_SWIPE:
			_fire_tap("lock_next" if has_lock else "lock_on")
	else:
		var a := _router.release(index)
		if a == "attack":
			_end_attack(cancel)
		elif a != "":
			_release_action(a)


## cancel: no light tap (slid off, interrupted); a heavy that already fired still releases.
func _end_attack(cancel := false) -> void:
	if _attack_heavy:
		held.erase("attack_heavy")
		_released.append("attack_heavy")
	elif not cancel and PressClassifier.classify(_attack_time) == "light":
		_fire_tap("attack_light")
	_attack_finger = -1
	_attack_time = 0.0
	_attack_heavy = false


func _fire_press(action: String) -> void:
	_pressed.append(action)


func _fire_tap(action: String) -> void:
	_pressed.append(action)
	_released.append(action)


func _release_action(action: String) -> void:
	held.erase(action)
	_released.append(action)


func _cam_sens() -> float:
	return float(SaveGame.setting("cam_sens", 1.0))


func _view_size() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_visible_rect().size
	return Vector2(1280, 720)


## Quick slot `slot`'s button (and the HUD chip): above Skill, left of Jump.
static func quick_rect(view: Vector2, slot: int) -> Rect2:
	var ax := view.x - MARGIN - ATTACK_SIZE
	var ay := view.y - MARGIN - ATTACK_SIZE
	return Rect2(ax - 30.0 - slot * (QUICK_SIZE + 10.0), ay - 200.0, QUICK_SIZE, QUICK_SIZE)


## The pause button, top right.
static func pause_rect(view: Vector2) -> Rect2:
	return Rect2(view.x - MARGIN - PAUSE_SIZE, MARGIN, PAUSE_SIZE, PAUSE_SIZE)


## Button layout in a thumb arc at the bottom-right, from the viewport size.
func _rebuild() -> void:
	var s := _view_size()
	var m := MARGIN
	var atk := ATTACK_SIZE
	var small := 96.0
	var ax := s.x - m - atk
	var ay := s.y - m - atk
	var buttons := {
		"attack": Rect2(ax, ay, atk, atk),
		"dodge": Rect2(ax - small - 14, ay + atk - small, small, small),
		"guard": Rect2(ax - small - 14, ay - small - 4, small, small),
		"skill": Rect2(ax + 4, ay - small - 14, small, small),
		"jump": Rect2(ax + atk - small, ay - small * 2 - 28, small, small),
	}
	if interact_visible:
		buttons["interact"] = Rect2(ax - small * 2 - 28, ay + atk - small, small, small)
	for i in quick_count:
		buttons["quick_%d" % (i + 1)] = quick_rect(s, i)
	if lantern_slot >= 0:
		buttons["quick_3"] = quick_rect(s, lantern_slot)
	buttons["pause"] = pause_rect(s)
	_rects = buttons.duplicate()
	_rects["lock"] = Rect2(s.x - m - small, ay - small * 2 - 28 - small - 14, small, small)
	_router.set_buttons(buttons)
	if _canvas != null:
		_canvas.queue_redraw()


func _draw_ui() -> void:
	if not touch_active:
		return
	if _stick_finger != -1:
		_canvas.draw_circle(_stick_origin, STICK_RADIUS, Color(1, 1, 1, 0.10))
		_canvas.draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 3.0)
		_canvas.draw_circle(_stick_origin + move * STICK_RADIUS, 34.0, Color(1, 1, 1, 0.35))
	var labels := {"attack": "Attack", "dodge": "Dodge", "guard": hero_label, "skill": skill_label,
			"jump": "Jump", "interact": interact_label, "lock": "Lock", "quick_1": "", "quick_2": "", "quick_3": "",
			"pause": "II"}
	for id in _rects:
		var r: Rect2 = _rects[id]
		var on: bool = (id == "attack" and _attack_finger != -1) or held.has(id) \
				or (id == "lock" and _lock_finger != -1)
		_canvas.draw_circle(r.get_center(), r.size.x * 0.5, BUTTON_ON if on else BUTTON_COLOR)
		_canvas.draw_arc(r.get_center(), r.size.x * 0.5, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 2.0)
		if id == "attack" and _attack_finger != -1 and not _attack_heavy:
			var f := clampf(_attack_time / PressClassifier.HOLD, 0.0, 1.0)
			_canvas.draw_arc(r.get_center(), r.size.x * 0.5 + 6.0, -PI / 2.0, -PI / 2.0 + TAU * f,
					32, UiKit.ACCENT, 4.0)
		var font: Font = UiKit.font() if UiKit.font() != null else ThemeDB.fallback_font
		var fs := 26 if id == "attack" else 20
		_canvas.draw_string(font, Vector2(r.position.x, r.get_center().y + fs * 0.35),
				labels[id], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UiKit.TEXT)
