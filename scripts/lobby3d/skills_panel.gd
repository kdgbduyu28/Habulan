class_name SkillsPanel
extends VBoxContainer
## The skill tree (lobby panel): a tab per hero, three branches side by side, each read from the
## top down. A skill shows its cost, or why it can't be learned yet. Reset is free and asks once
## (the button itself turns into "Sure?"), then hands back every point. `changed` tells the lobby.

signal changed
## "Moves": what this hero can do already, and the practice yard.
signal moves_requested(hero: String)

var save: SaveGame
var hero := "totoy"
var reset_button: Button
var moves_button: Button
## Skill id -> its Learn button (only skills not learned yet).
var learn_buttons: Dictionary = {}
var points_label: Label
var _tabs: Dictionary = {}
var _body: VBoxContainer
var _sure := false


func setup(p_save: SaveGame, p_hero: String) -> void:
	save = p_save
	add_theme_constant_override("separation", 10)
	var bar := UiKit.hbox(8)
	add_child(bar)
	for id: String in Db.HERO_IDS:
		var b := MenuKit.tab(id.capitalize(), 120, id)
		b.pressed.connect(show_hero.bind(id))
		bar.add_child(b)
		_tabs[id] = b
	points_label = UiKit.label("", 24, UiKit.ACCENT)
	points_label.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	bar.add_child(points_label)
	moves_button = UiKit.button("Moves", UiKit.PANEL_LIGHT, 20, 130)
	moves_button.focus_mode = Control.FOCUS_ALL
	moves_button.pressed.connect(func() -> void: moves_requested.emit(hero))
	bar.add_child(moves_button)
	reset_button = UiKit.button("Reset", UiKit.PANEL, 20, 130)
	reset_button.focus_mode = Control.FOCUS_ALL
	reset_button.pressed.connect(press_reset)
	bar.add_child(reset_button)
	_body = MenuKit.scroll_body(self)
	show_hero(p_hero if Db.HERO_IDS.has(p_hero) else "totoy")


func initial_focus() -> Control:
	return _tabs[hero]


func show_hero(id: String) -> void:
	hero = id
	_sure = false
	for k in _tabs:
		MenuKit.select_tab(_tabs[k], k == id)
	_rebuild()


func learn(id: String) -> bool:
	if not Skills.learn(save, hero, id):
		return false
	Audio.sfx("oneup")
	_done()
	return true


## First press asks, second press forgets this hero's skills.
func press_reset() -> void:
	if not _sure:
		_sure = true
		reset_button.text = "Sure?"
		return
	if Skills.reset(save, hero):
		Audio.sfx("page")
		_done()


func _done() -> void:
	_sure = false
	Game.persist()
	_rebuild()
	changed.emit()


func _rebuild() -> void:
	var idx := UiKit.focus_index(_body)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	learn_buttons.clear()
	var free := Skills.free_points(save, hero)
	points_label.text = "%d of %d points free" % [free, Skills.total_points(save)]
	reset_button.text = "Reset"
	reset_button.disabled = Skills.spent(save, hero) == 0
	var row := UiKit.hbox(12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	for b: Dictionary in Skills.branches(hero):
		var col := UiKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = 1.0
		row.add_child(col)
		col.add_child(UiKit.label(str(b.name), 26, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
		col.add_child(_centred(UiKit.body(str(b.text), 19, UiKit.MUTED)))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		col.add_child(gap)
		var first := true
		for s: Dictionary in b.skills:
			var why := Skills.why_not(save, hero, str(s.id))
			if not first:
				col.add_child(_link(Skills.learned(save, hero, str(s.id)), why.begins_with("Learn ")))
			first = false
			col.add_child(_card(s, why))
	if Skills.total_points(save) == 0:
		_body.add_child(_centred(UiKit.body("Every level you gain gives each hero a point to spend here.", 18, UiKit.MUTED)))
	UiKit.restore_focus(_body, idx)


static func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## The line between two skills: gold once the lower one is learned, faint while it is out of reach.
static func _link(done: bool, far: bool) -> Control:
	var r := ColorRect.new()
	r.color = UiKit.ACCENT if done else Color(UiKit.MUTED, 0.25 if far else 0.8)
	r.custom_minimum_size = Vector2(5, 14)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _card(s: Dictionary, why: String) -> Control:
	var id := str(s.id)
	var had := Skills.learned(save, hero, id)
	var p := PanelContainer.new()
	var edge := UiKit.OK if had else (UiKit.ACCENT if why == "" else Color(UiKit.MUTED, 0.3))
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 12, 3, edge, 10))
	var v := UiKit.vbox(4)
	p.add_child(v)
	v.add_child(UiKit.label(str(s.name), 21, UiKit.MUTED if why.begins_with("Learn ") else UiKit.TEXT))
	if bool(s.get("new_move", false)):
		v.add_child(MenuKit.chip("star", "New move", 19, UiKit.ACCENT))
	v.add_child(UiKit.body(str(s.text), 19, UiKit.MUTED))
	if had:
		v.add_child(MenuKit.chip("check", "Learned", 18, UiKit.OK))
		return p
	var cost := int(s.cost)
	if why != "":
		v.add_child(UiKit.label("%d point%s  ·  %s" % [cost, "" if cost == 1 else "s", why], 18, UiKit.MUTED))
		return p
	var b := UiKit.button("Learn  (%d)" % cost, UiKit.ACCENT, 18, 100)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(learn.bind(id))
	v.add_child(b)
	learn_buttons[id] = b
	return p
