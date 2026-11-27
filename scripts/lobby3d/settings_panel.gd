class_name SettingsPanel
extends VBoxContainer
## Settings (lobby and pause menu). Every change goes to Game.save.settings, is applied and
## persisted.

var save: SaveGame
var _body: VBoxContainer


func setup(p_save: SaveGame) -> void:
	save = p_save
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = UiKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	for key in ["music", "sfx", "cam_invert_y"]:
		var cb := CheckButton.new()
		cb.text = str(key).replace("_", " ").capitalize()
		cb.button_pressed = bool(save.settings.get(key, false))
		cb.focus_mode = Control.FOCUS_ALL
		cb.custom_minimum_size = Vector2(0, UiKit.TOUCH)
		cb.toggled.connect(set_value.bind(str(key)))
		_body.add_child(cb)
	_body.add_child(UiKit.label("Version %s" % str(ProjectSettings.get_setting("application/config/version", "")), 18, UiKit.MUTED))


func set_value(value: Variant, key: String) -> void:
	save.settings[key] = value
	Game.apply_settings()
	Game.persist()
