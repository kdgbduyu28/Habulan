class_name NightWatch
extends CanvasLayer
## One boss level played as one of the six nights (SixNights): the clock on the screen, the way to
## the next night when the boss falls, and the end of the run when the hero does or all six are down.

const REST := 3.0
const PANEL_DELAY := 1.6

var run: SixNights = null
var level: Level = null
## The end-of-run screen, once it is up.
var panel: Control = null
var again_button: Button
var _clock: Label
var _over := false


func setup(p_level: Level, p_run: SixNights) -> void:
	name = "NightWatch"
	layer = 30
	level = p_level
	run = p_run
	if run.quarters > 0:
		level.hero.vitals.quarters = clampi(run.quarters, 1, level.hero.vitals.max_quarters)
	if run.long:
		level.hero.vitals.taken_mult *= SixNights.LONG_HURT
		for n in level.get_tree().get_nodes_in_group("enemies"):
			if n is Enemy and level.is_ancestor_of(n) and LayoutValidator.is_boss((n as Enemy).kind):
				var e := n as Enemy
				e.max_hp = roundi(e.max_hp * SixNights.LONG_HP)
				e.hp = e.max_hp
	_clock = UiKit.label("", 22, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_clock.name = "Clock"
	_clock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_clock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_clock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_clock.offset_bottom = -14
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clock)
	_tick()


func _process(_delta: float) -> void:
	if not _over:
		_tick()


func _tick() -> void:
	_clock.text = _title() + " %d of %d   %s" % [run.night + 1, SixNights.LEVELS.size(), Level.format_time(run.time + level.elapsed)]


func _title() -> String:
	return "Long night" if run.long else "Night"


func boss_down() -> void:
	if _over or level._dying or level.hero.vitals.is_dead():
		return
	_over = true
	run.beat(level.elapsed, level.hero.vitals.quarters)
	level.end_night()
	level.hud.hide_boss()
	_clock.text = _title() + " %d of %d   %s" % [run.night, SixNights.LEVELS.size(), Level.format_time(run.time)]
	if run.is_won():
		_later(PANEL_DELAY, _finish)
		return
	Audio.sfx("oneup")
	var note := UiKit.brush_label("NIGHT %d SURVIVED" % run.night, 44, "gold")
	note.name = "Survived"
	note.set_anchors_preset(Control.PRESET_CENTER)
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	note.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(note)
	_later(REST, _next)


func hero_down() -> void:
	if _over:
		return
	_over = true
	run.time += level.elapsed
	level.end_night()
	_finish()


func _later(seconds: float, what: Callable) -> void:
	var t := create_tween()
	t.tween_interval(seconds)
	t.tween_callback(what)


func _next() -> void:
	if Game.nights == run:
		Game.start_level(run.level_id())


## The run is over: into the save, and on the screen.
func _finish() -> void:
	if panel != null:
		return
	var out := run.settle(Game.save)
	Game.nights = null
	Game.persist()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clock.visible = false
	_show(out)


func _show(out: Dictionary) -> void:
	panel = Control.new()
	panel.name = "NightsOver"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.add_child(UiKit.dimmer(0.78))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)
	var v := UiKit.vbox(16)
	v.custom_minimum_size = Vector2(760, 0)
	center.add_child(v)
	v.add_child(UiKit.brush_label(("ALL SIX LONG NIGHTS" if out.long else "ALL SIX NIGHTS") if out.won else "THE NIGHT WINS", 46, "gold" if out.won else "red"))
	var box := UiKit.panel(UiKit.PANEL, 20, 24)
	v.add_child(box)
	var col := UiKit.vbox(14)
	box.add_child(col)
	col.add_child(NightsPanel.faces(int(out.night), 92))
	var said := "%s beat all six." % str(Db.hero_def(run.hero_id).get("name", run.hero_id)) if out.won \
			else "You beat %d of 6. %s stopped you." % [int(out.night), str(Db.world(int(out.night) + 1).get("boss", "The boss"))]
	col.add_child(UiKit.label(said, 24, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UiKit.label("Time  %s" % Level.format_time(float(out.time)), 30, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	if out.new_best:
		_add_chip(col, "Best time!  +%d gold" % int(out.gold), UiKit.OK)
	elif float(out.best) >= 0.0:
		col.add_child(UiKit.label("Best  %s" % Level.format_time(float(out.best)), 22, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if out.prize:
		_add_chip(col, "You won the %s. Wear it from Equipment." % str(Db.charms()[SixNights.PRIZE].name), UiKit.ACCENT)
		_add_chip(col, "The long nights are open.", UiKit.ACCENT)
	var buttons := UiKit.hbox(16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	again_button = UiKit.button("Try again", UiKit.PANEL_LIGHT, 24, 200)
	again_button.focus_mode = Control.FOCUS_ALL
	again_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	again_button.pressed.connect(func() -> void: Game.play_nights(run.hero_id, run.long))
	buttons.add_child(again_button)
	var home := UiKit.brush_button("BACK TO CAMP", 32, Vector2(340, 88))
	home.focus_mode = Control.FOCUS_ALL
	home.pressed.connect(func() -> void: Game.leave_to_lobby({}))
	buttons.add_child(home)
	home.grab_focus.call_deferred()


func _add_chip(col: Control, text: String, color: Color) -> void:
	var c := MenuKit.chip("star", text, 22, color)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(c)
