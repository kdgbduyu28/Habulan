class_name Tutorial
extends CanvasLayer
## The tutorial phase of a first-time player's first 1-1: a short welcome, then STEPS one at a
## time with their progress ("2 / 8"), each ticked when the player does it, then a send-off.
## It only listens to the level's input snapshot: nothing is ever locked or taken away, every
## move can be practised without an enemy, and the player may simply walk on. "Interact" jumps
## the queue whenever something in reach can be used. Skip works by click, touch, a free key and a
## free pad button (both shown on it). Finishing or skipping sets save.seen["tips_done"] and
## persists at once; steps already done are kept in save.seen ("tip_<step>"), so a resumed run
## carries on where it was. Off while settings.control_tips is off; hidden during dialogue, pause and death.

signal finished(skipped: bool)

const LEVEL_ID := "1-1"
const DONE_KEY := "tips_done"
const STEP_KEY := "tip_"
const STEPS: PackedStringArray = ["move", "camera", "attack", "dodge", "guard", "skill", "lock_on", "interact"]
const WELCOME_TIME := 3.2
const TICK_TIME := 0.9
const OUTRO_TIME := 2.6
const MOVE_TIME := 0.5
const CAMERA_TURN := 0.6
const STICK_TURN := 2.5  ## rad/s of a full right stick, for CAMERA_TURN
const GUARD_TIME := 0.15
const TOP := 98.0
const WIDTH := 600.0
const LAYER := 21  ## over the touch controls (20), under dialogue, fades and pause
## Skip takes the first of these that no action uses.
const SKIP_KEYS: Array[Key] = [KEY_K, KEY_X, KEY_N, KEY_B, KEY_J, KEY_BACKSPACE, KEY_F9]
const SKIP_PADS: Array[JoyButton] = [JOY_BUTTON_BACK, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_MISC1]
const PAD_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "L3", 8: "R3",
		9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}
const AXIS_NAMES := {0: "Left stick", 1: "Left stick", 2: "Right stick", 3: "Right stick", 4: "LT", 5: "RT"}
const MOUSE_NAMES := {1: "Left click", 2: "Right click", 3: "Middle click", 4: "Wheel up", 5: "Wheel down"}
const ICONS := {"move": "turn", "camera": "screen", "attack": "attack", "dodge": "dodge", "guard": "guard",
		"skill": "star", "lock_on": "lock", "interact": "use"}

## "welcome", "step", "tick" (the step just done shows its tick), "outro" or "over".
var phase := "welcome"
var step := ""

var _level: Level = null
var _done: Dictionary = {}
var _t := 0.0
var _amount := 0.0
var _was_busy := false
var _had_target := false
var _shown_key := ""
var _panel: PanelContainer
var _icon: TextureRect
var _count: Label
var _line: HBoxContainer
var _pips: HBoxContainer
var _skip: Button


## True when `save` belongs to a first-time player starting (or resuming) `level_id`.
static func wanted(level_id: String, save: SaveGame) -> bool:
	return level_id == LEVEL_ID and save != null and not save.seen.has(DONE_KEY) \
			and not save.cleared.has(LEVEL_ID) and bool(SaveGame.setting("control_tips", true))


## The tutorial for `level`, or null when it isn't wanted. `resumed` is true for a run that
## comes back at a checkpoint: with no step done, that run is older than the tutorial.
static func start_for(level: Level, save: SaveGame, resumed := false) -> Tutorial:
	if level == null or level.layout == null or not wanted(level.layout.id, save):
		return null
	var t := Tutorial.new()
	for s in STEPS:
		if save.seen.has(STEP_KEY + s):
			t._done[s] = true
	if resumed and t._done.is_empty():
		t.free()
		return null
	t._level = level
	return t


func _init() -> void:
	name = "Tutorial"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS  # so it can hide itself while the game is paused


func _ready() -> void:
	_build()
	if not _done.is_empty():
		_next()  # carrying on: no second welcome
	_refresh()


# --- progress ---------------------------------------------------------------------------------

func done_count() -> int:
	return _done.size()


func is_done(s: String) -> bool:
	return _done.has(s)


## "2 / 8".
func progress_text() -> String:
	return "%d / %d" % [mini(_done.size() + (0 if phase == "tick" else 1), STEPS.size()), STEPS.size()]


func _physics_process(delta: float) -> void:
	if phase == "over" or _level == null or not is_instance_valid(_level):
		return
	if not bool(SaveGame.setting("control_tips", true)):
		_close()
		return
	if _level.cleared:
		_finish(false)
		return
	# Talking to someone pauses the tree within the same frame as the press: that frame counts.
	var paused := get_tree().paused
	var busy := paused or _busy_level()
	var blocked := busy and _was_busy
	_was_busy = busy
	visible = not busy
	if _level.hud != null and is_instance_valid(_level.hud):
		_level.hud.toast_top = TOP + _panel.size.y + 8.0 if visible else HUD3D.TOAST_TOP
	if blocked:
		return
	_t += delta
	match phase:
		"welcome":
			if _t >= WELCOME_TIME:
				_next()
		"step":
			_maybe_interact_first()
			if _performed(delta):
				complete(step)
		"tick":
			if _t >= TICK_TIME:
				_next()
		"outro":
			if _t >= OUTRO_TIME:
				_close()
	if phase != "over":
		_had_target = _level.hero != null and is_instance_valid(_level.hero.interact_target)
		_refresh()


func _busy_level() -> bool:
	return _level._dying or (_level.dialogue_box != null and is_instance_valid(_level.dialogue_box))


## Marks `s` done: its tick shows, then the next step. The last one finishes the tutorial.
func complete(s: String) -> void:
	if phase == "over" or phase == "outro" or not STEPS.has(s) or _done.has(s):
		return
	_done[s] = true
	step = s
	_set_phase("tick")
	Audio.sfx("ui_click")
	var sv := _save()
	if sv != null:
		sv.seen[STEP_KEY + s] = true  # written with the next save (a checkpoint, quitting)
	if _done.size() >= STEPS.size():
		_remember()  # at once, not after the send-off
	_refresh()


func _next() -> void:
	for s in STEPS:
		if not _done.has(s):
			step = s
			_set_phase("step")
			return
	step = ""
	_set_phase("outro")
	_remember()


func _set_phase(p: String) -> void:
	phase = p
	_t = 0.0
	_amount = 0.0


## Something in reach can be used now: teach that while it is there, then go back.
func _maybe_interact_first() -> void:
	var here := _level.hero != null and is_instance_valid(_level.hero.interact_target)
	if here and step != "interact" and not _done.has("interact"):
		step = "interact"
		_set_phase("step")
	elif not here and not _had_target and step == "interact":
		_next()  # walked away: the other steps come first


func _performed(delta: float) -> bool:
	var i := _level.input
	if i == null:
		return false
	match step:
		"move":
			_amount += delta if i.move.length() > 0.4 else 0.0
			return _amount >= MOVE_TIME
		"camera":
			_amount += i.cam_delta.length() + i.cam.length() * STICK_TURN * delta
			return _amount >= CAMERA_TURN
		"attack":
			return i.pressed.get("attack_light", false) or i.pressed.get("attack_heavy", false)
		"dodge", "skill":
			return i.pressed.get(step, false)
		"guard":
			_amount = _amount + delta if i.held.get("guard", false) or i.held.get("aim", false) else 0.0
			# A quick tap casts or shoots: that is the move too.
			return _amount >= GUARD_TIME or ((i.released.get("guard", false) or i.released.get("aim", false)) and _t > 0.3)
		"lock_on":
			return i.pressed.get("lock_on", false) or _level.lock_on.target != null
		"interact":
			return i.pressed.get("interact", false) and (_had_target
					or is_instance_valid(_level.hero.interact_target))
	return false


# --- skipping and remembering -------------------------------------------------------------------

## The Skip button, key or pad button.
func skip() -> void:
	if phase == "over":
		return
	_finish(true)


func _finish(skipped: bool) -> void:
	_remember()
	_close(skipped)


## Never again on this save, written at once.
func _remember() -> void:
	var s := _save()
	if s == null or s.seen.has(DONE_KEY):
		return
	for k in STEPS:
		s.seen.erase(STEP_KEY + k)
	s.seen[DONE_KEY] = true
	Game.persist()


func _close(skipped := false) -> void:
	if phase == "over":
		return
	phase = "over"
	visible = false
	if _level != null and is_instance_valid(_level) and _level.hud != null and is_instance_valid(_level.hud):
		_level.hud.toast_top = HUD3D.TOAST_TOP
	finished.emit(skipped)
	queue_free()


func _save() -> SaveGame:
	return Game.save


## The first free key for Skip (nothing the player bound).
static func skip_key() -> Key:
	for k in SKIP_KEYS:
		if not _bound(func(ev: InputEvent) -> bool:
				return ev is InputEventKey and ((ev as InputEventKey).physical_keycode == k or (ev as InputEventKey).keycode == k)):
			return k
	return KEY_F10


static func skip_pad() -> JoyButton:
	for b in SKIP_PADS:
		if not _bound(func(ev: InputEvent) -> bool:
				return ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == b):
			return b
	return JOY_BUTTON_PADDLE1


## Whether any game action (not Godot's own ui_ ones) has an event `test` accepts.
static func _bound(test: Callable) -> bool:
	for a in InputMap.get_actions():
		if str(a).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(a):
			if test.call(ev):
				return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or phase == "over" or phase == "outro" or get_tree().paused:
		return
	var hit := false
	if event is InputEventKey:
		var k := event as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		hit = k.pressed and not k.echo and code == skip_key()
	elif event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		hit = j.pressed and j.button_index == skip_pad()
	if hit:
		get_viewport().set_input_as_handled()
		skip()


# --- wording ----------------------------------------------------------------------------------

## The key or button of `action` on `device` ("kbd" or "pad"), from the player's own bindings.
static func key_name(action: String, device: String) -> String:
	for part in Bindings.describe(action).split(" / "):
		var pad := part.begins_with("Pad ") or part.begins_with("Axis ")
		if pad != (device == "pad"):
			continue
		if part.begins_with("Pad "):
			return str(PAD_NAMES.get(int(part.substr(4)), part))
		if part.begins_with("Axis "):
			return str(AXIS_NAMES.get(int(part.substr(5)), part))
		if part.begins_with("Mouse "):
			return str(MOUSE_NAMES.get(int(part.substr(6)), part))
		return part
	return "—"


## [before, the key, after] for step `s` on `device`; `labels` are the hero's button labels.
static func words(s: String, device: String, labels: Dictionary) -> PackedStringArray:
	var touch := device == "touch"
	var guard := str(labels.get("guard", "Guard"))
	var tool := str(labels.get("skill", "Skill"))
	var guard_does: String = {"Aim": "to aim, let go to shoot", "Cast": "to cast your spell"}.get(guard,
			"to guard. It blocks hits from the front")
	var tool_does: String = {"Lid": "to throw your lid", "Ammo": "to change ammo", "Spell": "to change spell, or hold it for the ward"}.get(tool,
			"to use your skill")
	var press := "Tap" if touch else "Press"
	match s:
		"move":
			if touch:
				return ["Drag on the", "left side", "to move"]
			if device == "pad":
				return ["Push the", key_name("move_forward", "pad"), "to move"]
			return ["Use", " ".join([key_name("move_forward", device), key_name("move_left", device),
					key_name("move_back", device), key_name("move_right", device)]), "to move"]
		"camera":
			if touch:
				return ["Drag on the", "right side", "to look around"]
			if device == "pad":
				return ["Push the", key_name("cam_left", "pad"), "to look around"]
			return ["Move the", "mouse", "to look around"]
		"attack":
			if touch:
				return ["Tap", "Attack", "to strike. Hold it for a heavy hit"]
			return ["", key_name("attack_light", device), "to strike, %s for a heavy hit" % key_name("attack_heavy", device)]
		"dodge":
			return [press, "Dodge" if touch else key_name("dodge", device), "to dodge. Keep holding it to sprint"]
		"guard":
			return ["Hold", guard if touch else key_name("guard", device), guard_does]
		"skill":
			return [press, tool if touch else key_name("skill", device), tool_does]
		"lock_on":
			return [press, "Lock" if touch else key_name("lock_on", device), "to face an enemy, or look ahead"]
		"interact":
			return [press, "Use" if touch else key_name("interact", device), "near people and things"]
	return ["", "", ""]


## The whole line on screen as plain text.
func text() -> String:
	var w := _words_now()
	return " ".join(w).strip_edges()


func _device() -> String:
	return _level.hud.device() if _level != null and _level.hud != null and is_instance_valid(_level.hud) else "kbd"


func _words_now() -> PackedStringArray:
	match phase:
		"welcome":
			return ["Welcome to the forest!", "", "Let's try the basics."]
		"outro":
			return ["You're ready.", "", "Follow the old footpath!"]
	if step == "camera" and _device() == "kbd" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return ["Click, then move the", "mouse", "to look around"]  # the click hands the mouse to the game
	return words(step, _device(), _level.button_labels() if _level != null else {})


# --- the panel ----------------------------------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UiKit.brush("gold", 40.0, 14.0))
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_top = TOP
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_panel)
	var row := UiKit.hbox(14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	_icon = UiKit.icon_rect("star", 46)
	row.add_child(_icon)
	var col := UiKit.vbox(6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	_line = UiKit.hbox(7)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_line)
	var foot := UiKit.hbox(12)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)
	_count = UiKit.label("", 18, UiKit.MUTED)
	foot.add_child(_count)
	_pips = UiKit.hbox(5)
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_pips)
	for s in STEPS:
		var slot := Panel.new()
		slot.name = s
		slot.custom_minimum_size = Vector2(20, 20)
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(slot)
		var tick := UiKit.icon_rect("check", 20)
		tick.name = "Tick"
		slot.add_child(tick)
	_skip = UiKit.button("Skip", UiKit.PANEL_LIGHT, 19)
	_skip.name = "Skip"
	_skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skip.pressed.connect(skip)
	row.add_child(_skip)


## Rebuilds the words only when they change.
func _refresh() -> void:
	if _panel == null:
		return
	var dev := _device()
	var hint := ""
	match dev:
		"pad":
			hint = " [%s]" % str(PAD_NAMES.get(int(skip_pad()), "Pad %d" % int(skip_pad())))
		"kbd":
			hint = " [%s]" % OS.get_keycode_string(skip_key())
	var w := _words_now()
	var key := "|".join(w) + phase + step + dev + hint + str(_done.size())
	if key == _shown_key:
		return
	_shown_key = key
	_skip.text = "Skip" + hint
	_skip.visible = phase != "outro"
	var ticked := phase == "tick"
	var col := UiKit.OK if ticked else UiKit.TEXT
	for c in _line.get_children():
		_line.remove_child(c)
		c.queue_free()
	for i in 3:
		if w[i] == "":
			continue
		var l := UiKit.label(w[i], 22, UiKit.ACCENT if i == 1 and not ticked else col)
		if i == 1:
			l.add_theme_stylebox_override("normal", _cap())
		_line.add_child(l)
	_icon.texture = UiKit.icon("check" if ticked or phase == "outro" else str(ICONS.get(step, "star")))
	_count.text = progress_text() if phase == "step" or ticked else ("Tutorial" if phase == "welcome" else "Done")
	for s in STEPS:
		var slot := _pips.get_node(NodePath(s)) as Panel
		var now := s == step and phase == "step"
		slot.add_theme_stylebox_override("panel", UiKit.box(Color("#2f5a34") if _done.has(s) else UiKit.PANEL_LIGHT, 10, 2,
				UiKit.ACCENT if now else (UiKit.OK if _done.has(s) else UiKit.EMBER), 0))
		(slot.get_node("Tick") as Control).visible = _done.has(s)
	_panel.reset_size()


## The keycap look round the key's name.
static func _cap() -> StyleBoxFlat:
	var b := UiKit.box(Color("#3a2417"), 7, 2, UiKit.EMBER, 9)
	b.content_margin_top = 1.0
	b.content_margin_bottom = 1.0
	return b
