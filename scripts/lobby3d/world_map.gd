class_name WorldMap
extends VBoxContainer
## The world map (opened by START ADVENTURE). Task 8 fills in the worlds and level cards.

var save: SaveGame


func setup(p_save: SaveGame) -> void:
	save = p_save
	add_child(UiKit.label("Dev rooms", 26, UiKit.ACCENT))
	var row := UiKit.hbox(10)
	add_child(row)
	for id in Db.DEV_LEVELS:
		var b := UiKit.button(str(Db.level(id).get("name", id)), UiKit.PANEL_LIGHT, 22, 180)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(Game.start_level.bind(id))
		row.add_child(b)
