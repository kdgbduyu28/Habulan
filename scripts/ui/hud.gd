class_name Hud
extends CanvasLayer
## In-game HUD: HP/XP/level, gold, pause, bag, boss bar, toasts, joystick, skill cluster,
## and a context button (Inspect / Talk) used on the overworld.
##
## Touch routing lives here so the joystick and skill buttons work with several fingers
## at once. Standard Buttons (pause, bag, context) use normal mouse/touch emulation.

signal pause_pressed
signal bag_pressed

var hero: Hero
var gameplay_input := true

var _hp_bar: ProgressBar
var _hp_text: Label
var _xp_bar: ProgressBar
var _name: Label
var _gold: Label
var _pause: Button
var _bag: Button
var _boss_box: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _toasts: VBoxContainer
var _joystick: Joystick
var _skill_buttons: Array = []
var _dodge: SkillButton
var _potion: SkillButton
var _context: Button
var _context_cb: Callable
var _root: Control


func _ready() -> void:
	add_to_group("hud")
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_top()
	_build_controls()
	Game.gold_changed.connect(func(g): _gold.text = "%d gold" % g)
	Game.potions_changed.connect(func(p, _s): _potion.counter = p)


func _build_top() -> void:
	var top := UiKit.panel(Color(0.08, 0.05, 0.06, 0.72), 0, 14)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	var row := UiKit.hbox(14)
	top.add_child(row)

	var left := UiKit.vbox(4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	_name = UiKit.label("", 22, UiKit.ACCENT)
	left.add_child(_name)
	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(0, 26)
	left.add_child(hp_stack)
	_hp_bar = UiKit.bar(Color("#c8383c"), 26)
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_stack.add_child(_hp_bar)
	_hp_text = UiKit.label("", 18, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_stack.add_child(_hp_text)
	_xp_bar = UiKit.bar(Color("#e0c34a"), 8)
	left.add_child(_xp_bar)

	var right := UiKit.vbox(6)
	row.add_child(right)
	_gold = UiKit.label("0 gold", 22, Color("#ffd86b"), HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(_gold)
	var btns := UiKit.hbox(8)
	right.add_child(btns)
	_bag = UiKit.button("Bag", UiKit.PANEL_LIGHT, 20, 72)
	_bag.pressed.connect(func(): bag_pressed.emit())
	btns.add_child(_bag)
	_pause = UiKit.button("II", UiKit.PANEL_LIGHT, 22, 56)
	_pause.pressed.connect(func(): pause_pressed.emit())
	btns.add_child(_pause)

	_boss_box = UiKit.vbox(4)
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.position = Vector2(-260, 150)
	_boss_box.custom_minimum_size = Vector2(520, 0)
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_boss_box)
	_boss_name = UiKit.label("", 24, Color("#ffb3a8"), HORIZONTAL_ALIGNMENT_CENTER)
	_boss_box.add_child(_boss_name)
	_boss_bar = UiKit.bar(Color("#a52a3a"), 18)
	_boss_box.add_child(_boss_bar)

	_toasts = UiKit.vbox(6)
	_toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toasts.position = Vector2(-300, 220)
	_toasts.custom_minimum_size = Vector2(600, 0)
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toasts)


func _build_controls() -> void:
	_joystick = Joystick.new()
	_joystick.anchor_left = 0.0
	_joystick.anchor_right = 0.55
	_joystick.anchor_top = 0.45
	_joystick.anchor_bottom = 1.0
	_root.add_child(_joystick)
	_joystick.moved.connect(_on_stick)

	var cluster := Control.new()
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.anchor_left = 1.0
	cluster.anchor_right = 1.0
	cluster.anchor_top = 1.0
	cluster.anchor_bottom = 1.0
	_root.add_child(cluster)
	# Offsets from the bottom-right corner (button centres).
	var spots := [Vector2(-300, -130), Vector2(-270, -285), Vector2(-140, -360)]
	for i in 3:
		var b := SkillButton.new()
		b.radius = 52.0
		cluster.add_child(b)
		b.position = spots[i] - Vector2(52, 52)
		b.tapped.connect(_on_skill.bind(i))
		_skill_buttons.append(b)
	_dodge = SkillButton.new()
	_dodge.radius = 64.0
	_dodge.label = "Dodge"
	_dodge.color = Color("#4a6a8a")
	cluster.add_child(_dodge)
	_dodge.position = Vector2(-130, -150) - Vector2(64, 64)
	_dodge.tapped.connect(_on_dodge)
	_potion = SkillButton.new()
	_potion.radius = 36.0
	_potion.label = "+"
	_potion.color = Color("#b8384a")
	_potion.rank = 0
	cluster.add_child(_potion)
	_potion.position = Vector2(-80, -480) - Vector2(36, 36)
	_potion.tapped.connect(_on_potion)

	_context = UiKit.button("", UiKit.ACCENT, 26, 220)
	_context.anchor_left = 0.5
	_context.anchor_right = 0.5
	_context.anchor_top = 1.0
	_context.anchor_bottom = 1.0
	_context.position = Vector2(-110, -560)
	_context.size = Vector2(220, 64)
	_context.visible = false
	_context.pressed.connect(trigger_context)
	_root.add_child(_context)


func _on_stick(v: Vector2) -> void:
	if hero != null:
		hero.move_input(v)


func _on_skill(i: int) -> void:
	if hero != null:
		hero.use_skill(i)


func _on_dodge() -> void:
	if hero != null:
		hero.dodge()


func _on_potion() -> void:
	if hero != null:
		hero.drink_potion()


func bind(h: Hero) -> void:
	hero = h
	hero.hp_changed.connect(_on_hp)
	_on_hp(hero.hp, hero.stats.max_hp)
	refresh_hero()


func refresh_hero() -> void:
	if hero == null:
		return
	var hs := hero.hero_state()
	_name.text = "%s · Lv %d" % [hs.display_name(), hs.level]
	_xp_bar.max_value = XpCurve.xp_to_next(hs.level)
	_xp_bar.value = hs.xp if hs.level < XpCurve.LEVEL_CAP else _xp_bar.max_value
	_gold.text = "%d gold" % Game.save.gold
	for i in 3:
		var s: Skill = hero.skills[i]
		var b: SkillButton = _skill_buttons[i]
		b.label = s.short_name()
		b.color = Db.hex_color(s.def.get("icon_color", "#888888"))
	_potion.counter = Game.save.potions


func _on_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_text.text = "%d / %d" % [ceili(hp), roundi(max_hp)]


func _process(_delta: float) -> void:
	if hero == null:
		return
	for i in 3:
		var s: Skill = hero.skills[i]
		var b: SkillButton = _skill_buttons[i]
		b.locked = not s.unlocked()
		b.lock_text = "Lv %d" % s.unlock_level()
		b.rank = s.rank()
		var cd := s.cooldown()
		b.cooldown_left = s.remaining
		b.cooldown_frac = s.remaining / cd if cd > 0.0 else 0.0
	_dodge.cooldown_left = hero.dodge_cooldown
	_dodge.cooldown_frac = hero.dodge_cooldown / Hero.DODGE_COOLDOWN
	_dodge.rank = 0
	_potion.counter = Game.save.potions
	if Game.in_run():
		_gold.text = "%d gold" % (Game.save.gold + Game.run.gold)


# --- touch routing -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if not gameplay_input or not _root.visible:
				return
			for b in _skill_buttons + [_dodge, _potion]:
				if b.hit(t.position):
					b.press()
					get_viewport().set_input_as_handled()
					return
			for c in [_pause, _bag, _context]:
				if c.visible and c.get_global_rect().has_point(t.position):
					return
			if _joystick.try_start(t.index, t.position):
				get_viewport().set_input_as_handled()
		else:
			_joystick.release(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _joystick.owns(d.index):
			_joystick.drag(d.index, d.position)


func set_gameplay_input(on: bool) -> void:
	gameplay_input = on
	if not on:
		_joystick.reset()


func set_controls_visible(on: bool) -> void:
	for b in _skill_buttons + [_dodge, _potion]:
		b.visible = on
	_joystick.visible = on


func show_bag(on: bool) -> void:
	_bag.visible = on


func set_context(text: String, cb: Callable) -> void:
	_context.text = text
	_context_cb = cb
	_context.visible = true


func clear_context() -> void:
	_context.visible = false
	_context_cb = Callable()


func has_context() -> bool:
	return _context.visible


func trigger_context() -> void:
	if _context.visible and _context_cb.is_valid():
		_context_cb.call()


func show_boss(boss_name: String, hp: float, max_hp: float) -> void:
	_boss_box.visible = true
	_boss_name.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


func set_boss_hp(hp: float, max_hp: float) -> void:
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


func hide_boss() -> void:
	_boss_box.visible = false


func toast(text: String, color := UiKit.TEXT, time := 2.2) -> void:
	var l := UiKit.label(text, 24, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toasts.add_child(l)
	while _toasts.get_child_count() > 4:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(time)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
