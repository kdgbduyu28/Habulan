extends Node
## Boot scene. With `--level=<id>` on the command line (smoke runs, tests) it goes straight into
## that 3D level with `--hero=<id>` (both parsed by the Game autoload). Without it, it shows a
## minimal dev picker (3 heroes x the dev levels, then Play) so the phone can reach every room
## until Plan 3's lobby. The pause menu's "Back to picker" returns here.

var _hero := "totoy"
var _level := "dev-room"
var _hero_buttons: Dictionary = {}
var _level_buttons: Dictionary = {}


func _ready() -> void:
	if Game.level_from_cli and not Game.want_picker:
		Game.start_level.call_deferred(Game.level_id)
		return
	Game.want_picker = false
	_hero = Game.selected_hero if Db.HERO_IDS.has(Game.selected_hero) else "totoy"
	_level = Game.level_id if Db.DEV_LEVELS.has(Game.level_id) else "dev-room"
	_build_picker()


func _build_picker() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DevPicker"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 28)
	center.add_child(panel)
	var v := UiKit.vbox(16)
	v.custom_minimum_size = Vector2(560, 0)
	panel.add_child(v)
	v.add_child(UiKit.label("Habulan — dev picker", 40, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var summary := Game.summary_text(Game.last_summary)
	Game.last_summary = {}
	if summary != "":
		v.add_child(UiKit.label(summary, 22, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label("Hero", 24, UiKit.MUTED))
	var heroes := UiKit.hbox(12)
	v.add_child(heroes)
	for id in Db.HERO_IDS:
		var b := UiKit.button(str(Db.hero_def(id).get("name", id)), UiKit.PANEL_LIGHT, 22, 170)
		b.pressed.connect(_pick_hero.bind(id))
		heroes.add_child(b)
		_hero_buttons[id] = b
	v.add_child(UiKit.label("Level", 24, UiKit.MUTED))
	var levels := UiKit.hbox(12)
	v.add_child(levels)
	for id in Db.DEV_LEVELS:
		var b := UiKit.button(str(Db.level(id).get("name", id)), UiKit.PANEL_LIGHT, 22, 170)
		b.pressed.connect(_pick_level.bind(id))
		levels.add_child(b)
		_level_buttons[id] = b
	var play := UiKit.button("Play", UiKit.ACCENT, 30)
	play.pressed.connect(_play)
	v.add_child(play)
	for b: Button in [play] + _hero_buttons.values() + _level_buttons.values():
		b.focus_mode = Control.FOCUS_ALL  # pad and keyboard can drive the picker
	_refresh()
	play.grab_focus.call_deferred()


func _pick_hero(id: String) -> void:
	_hero = id
	_refresh()


func _pick_level(id: String) -> void:
	_level = id
	_refresh()


## The chosen hero and level show as pressed (toggle look).
func _refresh() -> void:
	for id in _hero_buttons:
		(_hero_buttons[id] as Button).modulate = Color.WHITE if id == _hero else Color(1, 1, 1, 0.45)
	for id in _level_buttons:
		(_level_buttons[id] as Button).modulate = Color.WHITE if id == _level else Color(1, 1, 1, 0.45)


func _play() -> void:
	Game.select_hero(_hero)
	Game.start_level(_level)
