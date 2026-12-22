class_name LevelPanel
extends VBoxContainer
## A level's panel on the world map (its name is the frame's title): a picture of the level,
## "Recommended Lv X — you are Lv Y" (red when under), the hero-extra slots, the best time, the
## hero picked at the campfire (shown, not changed here) and PLAY, which has the focus and
## starts the level with that hero through Game.play.

var save: SaveGame
var level_id := ""
var hero_id := "totoy"
var hero_label: Label
var rec_label: Label
var play_button: Button
var _slots: HBoxContainer


func setup(p_save: SaveGame, id: String) -> void:
	save = p_save
	level_id = id
	hero_id = save.selected_hero if Db.HERO_IDS.has(save.selected_hero) else "totoy"
	add_theme_constant_override("separation", 18)
	var info := Campaign.card(save, id)
	var top := UiKit.hbox(24)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(top)
	top.add_child(WorldMap.framed(MoodArt.make(id), Vector2(330, 210)))
	var col := MenuKit.text_col(top, 10)
	rec_label = UiKit.label("", 22)
	col.add_child(rec_label)
	if Campaign.is_dev_room(id):
		col.add_child(UiKit.body("Dev room: stats are kept, World 1 progress isn't.", 18, UiKit.MUTED))
	var best := float((save.level_stats.get(id, {}) as Dictionary).get("best_time", -1.0))
	if best >= 0.0:
		col.add_child(MenuKit.chip("check", "Best time %s" % Level.format_time(best), 20, UiKit.OK))
	col.add_child(UiKit.label("Hero extras", 20, UiKit.MUTED))
	_slots = UiKit.hbox(8)
	col.add_child(_slots)
	for hero in Db.HERO_IDS:
		for e in ((info.extras as Dictionary).get(hero, []) as Array):
			_slots.add_child(WorldMap.make_slot(hero, bool((e as Dictionary).get("found", false)), 38))
	if _slots.get_child_count() == 0:
		_slots.add_child(UiKit.label("None in this level", 18, UiKit.MUTED))
	var foot := UiKit.hbox(16)
	add_child(foot)
	foot.add_child(MenuKit.face(hero_id, 72))
	hero_label = UiKit.label("Playing as %s" % str(Db.hero_def(hero_id).get("name", hero_id)), 24)
	hero_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(hero_label)
	play_button = UiKit.brush_button("PLAY", 38, Vector2(280, 88))
	play_button.focus_mode = Control.FOCUS_ALL
	play_button.pressed.connect(press_play)
	foot.add_child(play_button)
	_refresh()


func initial_focus() -> Control:
	return play_button


func frame_size() -> Vector2:
	return Vector2(820, 440)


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
