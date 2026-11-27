class_name LevelPanel
extends VBoxContainer
## A level's panel on the world map: its name, "Recommended Lv X — you are Lv Y" (red when
## under), the hero-extra slots, a hero switcher (the choice goes to save.selected_hero) and
## PLAY, which starts the level with that hero through Game.play.

var save: SaveGame
var level_id := ""
var hero_id := "totoy"
## Hero id -> switcher Button.
var hero_buttons: Dictionary = {}
var rec_label: Label
var play_button: Button
var _slots: HBoxContainer


func setup(p_save: SaveGame, id: String) -> void:
	save = p_save
	level_id = id
	hero_id = save.selected_hero if Db.HERO_IDS.has(save.selected_hero) else "totoy"
	add_theme_constant_override("separation", 14)
	var info := Campaign.card(save, id)
	add_child(UiKit.label(str(info.name), 36, UiKit.ACCENT))
	rec_label = UiKit.label("", 22)
	add_child(rec_label)
	if Campaign.is_dev_room(id):
		add_child(UiKit.label("Dev room: stats are kept, World 1 progress isn't.", 18, UiKit.MUTED))
	add_child(UiKit.label("Hero extras", 20, UiKit.MUTED))
	_slots = UiKit.hbox(8)
	add_child(_slots)
	for hero in Db.HERO_IDS:
		for e in ((info.extras as Dictionary).get(hero, []) as Array):
			_slots.add_child(WorldMap.make_slot(hero, bool((e as Dictionary).get("found", false)), 34))
	if _slots.get_child_count() == 0:
		_slots.add_child(UiKit.label("None in this level", 18, UiKit.MUTED))
	add_child(UiKit.label("Hero", 20, UiKit.MUTED))
	var row := UiKit.hbox(10)
	add_child(row)
	for hero in Db.HERO_IDS:
		var col := Db.hex_color(str(Db.hero_def(hero).get("color", "#777777")))
		var b := UiKit.button(str(Db.hero_def(hero).get("name", hero)), col.darkened(0.25), 20, 190)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(set_hero.bind(hero))
		row.add_child(b)
		hero_buttons[hero] = b
	play_button = UiKit.button("PLAY", UiKit.ACCENT, 34, 260)
	play_button.custom_minimum_size = Vector2(260, 72)
	play_button.focus_mode = Control.FOCUS_ALL
	play_button.pressed.connect(press_play)
	add_child(play_button)
	_refresh()
	play_button.grab_focus.call_deferred()


## Switches the hero for this run; written to save.selected_hero (and persisted) at once.
func set_hero(id: String) -> void:
	if not Db.HERO_IDS.has(id):
		return
	hero_id = id
	Game.select_hero(id)
	_refresh()


func can_play() -> bool:
	return WorldMap.status_for(Campaign.card(save, level_id)) == "open"


func press_play() -> void:
	if can_play():
		Game.play(level_id, hero_id)


## True when the player is under the recommended level.
func is_under_level() -> bool:
	return save.profile.level < int(Campaign.card(save, level_id).recommended)


static func recommended_text(rec: int, lv: int) -> String:
	return "Recommended Lv %d — you are Lv %d" % [rec, lv]


func _refresh() -> void:
	var rec := int(Campaign.card(save, level_id).recommended)
	rec_label.text = recommended_text(rec, save.profile.level)
	rec_label.add_theme_color_override("font_color", UiKit.DANGER if is_under_level() else UiKit.TEXT)
	for id in hero_buttons:
		(hero_buttons[id] as Button).modulate = Color.WHITE if id == hero_id else Color(1, 1, 1, 0.45)
