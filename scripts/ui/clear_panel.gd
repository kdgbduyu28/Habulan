class_name ClearPanel
extends CanvasLayer
## The level-end screen: the hero, the time, what was found, the XP bar filling from the old
## value to the new one (with a level-up moment), the quests finished, the hero extras and the
## secrets, then Continue (focused) and Replay. It only shows a clear that is already in the
## save (`summary` is LevelResult.apply's, from Game.apply_result); it changes nothing.

signal continue_pressed
signal replay_pressed

## Presses in the first moments are the jump or attack the hero was still doing.
const GUARD := 0.35
const START_DELAY := 0.5
const FILL_TIME := 1.1

var continue_button: Button
var replay_button: Button
var xp_bar: ProgressBar
var level_label: Label
## The "LEVEL UP" plate: invisible until the bar passes a level.
var level_up: Control
var _steps: Array[Dictionary] = []
var _step := 0
var _step_t := 0.0
var _age := 0.0


func _init() -> void:
	name = "ClearPanel"
	layer = 40


## `save` is the save after the clear was applied.
func setup(layout: LevelLayout, summary: Dictionary, save: SaveGame) -> void:
	var hero := str(summary.get("hero_id", "totoy"))
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UiKit.dimmer(0.72))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var sides := UiKit.hbox(24)
	center.add_child(sides)
	_add_hero(sides, hero)

	var v := UiKit.vbox(12)
	v.custom_minimum_size = Vector2(640, 0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sides.add_child(v)
	v.add_child(UiKit.brush_label("LEVEL CLEAR", 46, "gold"))
	var panel := UiKit.panel(UiKit.PANEL, 20, 24)
	v.add_child(panel)
	var col := UiKit.vbox(14)
	panel.add_child(col)
	var head := UiKit.hbox(12)
	col.add_child(head)
	var title := UiKit.label(layout.name, 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKit.label("Time  %s" % Level.format_time(float(summary.get("time", 0.0))), 24, UiKit.MUTED))
	_add_xp(col, summary)
	_add_finds(col, summary)
	_add_collectibles(col, layout, summary, save)
	for id in summary.get("quests_done", []):
		var note := "" if QuestBook.is_npc_quest(str(id)) else "  (claim it from Ermitanyo)"
		var line := MenuKit.chip("check", "Quest done: %s%s" % [str(QuestBook.def(str(id)).get("title", id)), note],
				20, UiKit.OK)
		line.set_meta("quest", str(id))
		col.add_child(line)

	var buttons := UiKit.hbox(16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	replay_button = UiKit.button("Replay", UiKit.PANEL_LIGHT, 24, 180)
	replay_button.focus_mode = Control.FOCUS_ALL
	replay_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	replay_button.pressed.connect(_press.bind(replay_pressed))
	buttons.add_child(replay_button)
	continue_button = UiKit.brush_button("CONTINUE", 32, Vector2(340, 88))
	continue_button.focus_mode = Control.FOCUS_ALL
	continue_button.pressed.connect(_press.bind(continue_pressed))
	buttons.add_child(continue_button)


func _ready() -> void:
	continue_button.grab_focus.call_deferred()


func _press(what: Signal) -> void:
	if _age >= GUARD:
		what.emit()


func _add_hero(parent: Control, hero: String) -> void:
	var tex := UiKit.hero_art(hero)
	if tex == null:
		return
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(430, 560)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)


# --- XP ---------------------------------------------------------------------------------------

func _add_xp(col: Control, summary: Dictionary) -> void:
	_steps = xp_steps(summary.get("before", {}), summary.get("after", {}))
	var head := UiKit.hbox(12)
	head.custom_minimum_size = Vector2(0, 46)
	col.add_child(head)
	level_label = UiKit.label("", 26, UiKit.ACCENT)
	head.add_child(level_label)
	level_up = UiKit.brush_label("LEVEL UP!  %s" % bonus_text(int(summary.get("levels_gained", 0))), 20, "solid_red")
	level_up.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	level_up.modulate.a = 0.0
	head.add_child(level_up)
	head.add_child(UiKit.label("+%d XP" % int(summary.get("xp", 0)), 26))
	xp_bar = UiKit.bar(UiKit.ACCENT, 24, UiKit.INK)
	xp_bar.max_value = 1.0
	xp_bar.step = 0.001
	col.add_child(xp_bar)
	_show_xp(0.0)


## The bar's fills, one per level touched: [{level, from, to}] with `from` / `to` 0..1.
static func xp_steps(before: Dictionary, after: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var last := int(after.get("level", 1))
	var from := _share(before)
	for lv in range(int(before.get("level", 1)), last):
		out.append({"level": lv, "from": from, "to": 1.0})
		from = 0.0
	out.append({"level": last, "from": from, "to": _share(after)})
	return out


static func _share(p: Dictionary) -> float:
	var lv := int(p.get("level", 1))
	return 1.0 if lv >= Profile.LEVEL_CAP else float(p.get("xp", 0)) / float(Profile.xp_to_next(lv))


static func bonus_text(levels: int) -> String:
	return "+%d%% damage  +%d stamina  +%d skill point%s" % [roundi(Profile.DAMAGE_PER_LEVEL * 100.0 * levels),
			int(Profile.STAMINA_PER_LEVEL * levels), levels, "" if levels == 1 else "s"]


func _show_xp(t: float) -> void:
	var s := _steps[_step]
	var top := int(s.level) >= Profile.LEVEL_CAP
	level_label.text = "Lv %d%s" % [int(s.level), " (max)" if top else ""]
	xp_bar.value = lerpf(float(s.from), float(s.to), ease(clampf(t, 0.0, 1.0), 0.5))


func _process(delta: float) -> void:
	_age += delta
	if _age < START_DELAY:
		return
	_step_t += delta / FILL_TIME
	if _step_t >= 1.0 and _step < _steps.size() - 1:
		_step += 1
		_step_t = 0.0
		_level_up()
	_show_xp(_step_t)


func _level_up() -> void:
	Audio.sfx("oneup")
	level_up.modulate.a = 1.0
	level_up.pivot_offset = level_up.size * 0.5
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(level_up, "scale", Vector2.ONE, 0.35).from(Vector2(1.7, 1.7))
	var flash := create_tween()
	flash.tween_property(xp_bar, "modulate", Color.WHITE, 0.5).from(Color(2.2, 2.0, 1.6))


# --- finds --------------------------------------------------------------------------------------

func _add_finds(col: Control, summary: Dictionary) -> void:
	var finds := {}
	if int(summary.get("gold", 0)) > 0:
		finds["gold"] = int(summary.gold)
	finds.merge(summary.get("mats", {}))
	if finds.is_empty():
		col.add_child(UiKit.label("No gold or materials this time", 20, UiKit.MUTED))
	else:
		col.add_child(MenuKit.amounts(finds, null, 24, "+"))


func _add_collectibles(col: Control, layout: LevelLayout, summary: Dictionary, save: SaveGame) -> void:
	var total := LevelResult.totals(layout)
	if int(total.extras) > 0:
		var row := UiKit.hbox(10)
		col.add_child(row)
		row.add_child(_count("Hero extras", (summary.get("extras", []) as Array).size(), int(total.extras)))
		var slots := Campaign.extras_slots(layout.id, save)
		for hero in slots:
			for e: Dictionary in slots[hero]:
				row.add_child(WorldMap.make_slot(hero, bool(e.found), 32))
	if int(total.secrets) > 0:
		col.add_child(_count("Secrets", (summary.get("secrets", []) as Array).size(), int(total.secrets)))


## "Secrets 1 / 2 this run".
func _count(what: String, found: int, total: int) -> Label:
	var l := UiKit.label("%s  %d / %d this run" % [what, found, total], 20,
			UiKit.OK if found >= total else UiKit.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
