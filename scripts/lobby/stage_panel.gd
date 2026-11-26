class_name StagePanel
extends VBoxContainer
## The panel for a tapped stage: name, recommended power against yours (green when ready,
## amber when below), the hero who will play it, stars earned, and PLAY.

var stage_key := ""


## Builds the modal frame for a stage; PLAY starts it.
static func open(id: String, viewport: Vector2) -> PanelFrame:
	var p := StagePanel.new()
	p.stage_key = id
	var def := Db.level(id)
	var title := "%s  %s" % [id, str(def.get("name", id))]
	return PanelFrame.make(title, p, viewport, 640.0, 470.0)


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	var def := Db.level(stage_key)
	var rec := int(def.get("recommended_power", 0))
	var save := Game.save
	var have := HeroStats.power_rating(Game.stats())
	var hero_def := Db.hero_def(save.active_hero)
	var col := LobbyMath.power_color(have, rec)

	var who := UiKit.hbox(14)
	add_child(who)
	who.add_child(LobbyArt.face_control(save.active_hero, 84))
	var who_col := UiKit.vbox(2)
	who_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(who_col)
	who_col.add_child(UiKit.label("Playing as %s" % str(hero_def.get("name", save.active_hero)), 26, UiKit.TEXT))
	who_col.add_child(UiKit.label("Lv. %d  -  %s" % [save.roster.hero(save.active_hero).level, str(hero_def.get("role", ""))], 20, UiKit.MUTED))

	var power := UiKit.panel(UiKit.PANEL_LIGHT, 14, 14)
	add_child(power)
	var pv := UiKit.vbox(4)
	power.add_child(pv)
	pv.add_child(UiKit.label("Recommended power: %d" % rec, 24, UiKit.TEXT))
	pv.add_child(UiKit.label("Your power: %d" % have, 28, col))
	pv.add_child(UiKit.label("Ready for this one." if have >= rec else "A bit under-powered. Upgrade gear and skills first, or risk it.", 18, col))

	var stars := save.progress.star_count(stage_key)
	if save.progress.cleared.has(stage_key):
		add_child(UiKit.label("Stars earned: %d / 3" % stars, 22, Color("#ffd24a")))
	else:
		add_child(UiKit.label("Stars: clear it, lose no lives, free every villager.", 18, UiKit.MUTED))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(spacer)
	var play := UiKit.button("PLAY", UiKit.ACCENT, 34)
	play.custom_minimum_size = Vector2(0, 76)
	play.focus_mode = Control.FOCUS_ALL
	play.pressed.connect(func(): Game.start_level(stage_key))
	add_child(play)
	play.grab_focus.call_deferred()
