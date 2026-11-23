class_name TouchControls
extends CanvasLayer
## On-screen controls: a floating stick on the left half and Shoot / Jump / Skill / Special
## buttons bottom-right. Multi-touch: each finger owns one control (TouchRouter for buttons).
## Drives Input.action_press / action_release. Shown only when a touchscreen is available.

const STICK_RADIUS := 90.0
const BUTTON_COLORS := {
	"shoot": Color("#d9534f"), "jump": Color("#5fc46a"),
	"skill": Color("#4f8fd9"), "special": Color("#e0a54a"),
}
const BUTTON_LABELS := {"shoot": "SHOOT", "jump": "JUMP", "skill": "SKILL", "special": "SPECIAL"}

var _router := TouchRouter.new()
var _pad: Control
var _rects := {}
var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _stick_held: Array = []


func _init() -> void:
	layer = 10


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	add_child(_pad)
	var on := DisplayServer.is_touchscreen_available()
	visible = on
	set_process_input(on)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	release_all()


## Release everything that is held (pause, stage end).
func release_all() -> void:
	for a in _router.held():
		Input.action_release(a)
	_router = TouchRouter.new(_rects)
	_set_stick(Vector2.ZERO)
	_stick_finger = -1
	if is_instance_valid(_pad):
		_pad.queue_redraw()


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	# action -> [centre offset from the bottom-right corner, size]
	var spec := {
		"shoot": [Vector2(150, 150), 128.0], "jump": [Vector2(310, 100), 112.0],
		"skill": [Vector2(290, 250), 100.0], "special": [Vector2(120, 340), 100.0],
	}
	_rects.clear()
	for a in spec:
		var c := s - (spec[a][0] as Vector2)
		var sz: float = spec[a][1]
		_rects[a] = Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
	_router.set_buttons(_rects)
	if _pad != null:
		_pad.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)


func _down(index: int, pos: Vector2) -> void:
	var action := _router.press(index, pos)
	if action != "":
		Input.action_press(action)
	elif _stick_finger < 0 and pos.x < get_viewport().get_visible_rect().size.x * 0.5:
		_stick_finger = index
		_stick_origin = pos
		_set_stick(Vector2.ZERO)
	_pad.queue_redraw()


func _drag(index: int, pos: Vector2) -> void:
	if index == _stick_finger:
		_set_stick(((pos - _stick_origin) / STICK_RADIUS).limit_length(1.0))
	else:
		_release_button(_router.move(index, pos))
	_pad.queue_redraw()


func _up(index: int) -> void:
	if index == _stick_finger:
		_stick_finger = -1
		_set_stick(Vector2.ZERO)
	else:
		_release_button(_router.release(index))
	_pad.queue_redraw()


func _release_button(action: String) -> void:
	if action != "" and not _router.is_held(action):
		Input.action_release(action)


func _set_stick(v: Vector2) -> void:
	_stick_vec = v
	var now := TouchRouter.stick_actions(v)
	for a in _stick_held:
		if not a in now:
			Input.action_release(a)
	for a in now:
		if not a in _stick_held:
			Input.action_press(a)
	_stick_held = now


func _draw_pad() -> void:
	if _stick_finger >= 0:
		_pad.draw_circle(_stick_origin, STICK_RADIUS, Color(1, 1, 1, 0.10))
		_pad.draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 3.0)
		_pad.draw_circle(_stick_origin + _stick_vec * STICK_RADIUS, 36.0, Color(1, 1, 1, 0.35))
	var font := UiKit.font()
	for a in _rects:
		var r: Rect2 = _rects[a]
		var c := r.get_center()
		var down := _router.is_held(a)
		var col: Color = BUTTON_COLORS[a]
		_pad.draw_circle(c, r.size.x * 0.5, Color(col, 0.75 if down else 0.35))
		_pad.draw_arc(c, r.size.x * 0.5, 0.0, TAU, 40, Color(1, 1, 1, 0.6), 3.0)
		if font != null:
			var fs := 22
			var tw := font.get_string_size(BUTTON_LABELS[a], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_pad.draw_string(font, c + Vector2(-tw * 0.5, fs * 0.35), BUTTON_LABELS[a],
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
