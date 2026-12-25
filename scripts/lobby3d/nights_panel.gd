class_name NightsPanel
extends VBoxContainer
## The six nights, from the world map: who waits, the rules, each hero's best time, and START with
## the hero picked at the campfire.

var save: SaveGame
var hero_id := "totoy"
var start_button: Button
## The long nights are picked (they open after a first win).
var long := false
## [the six nights, the long nights]; empty until the second opens.
var tabs: Array[Button] = []
## Hero id -> the label with their best time.
var times: Dictionary = {}


func setup(p_save: SaveGame) -> void:
	save = p_save
	hero_id = save.selected_hero if Db.HERO_IDS.has(save.selected_hero) else "totoy"
	add_theme_constant_override("separation", 14)
	_build()


## Shows the six nights, or the long ones.
func pick(p_long: bool) -> void:
	long = p_long and SixNights.is_long_known(save)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build()
	if is_inside_tree() and not tabs.is_empty():
		tabs[1 if long else 0].grab_focus()


func _build() -> void:
	tabs.clear()
	times.clear()
	if SixNights.is_long_known(save):
		var pair := UiKit.hbox(10)
		add_child(pair)
		for k in 2:
			var b := MenuKit.tab(["Six nights", "Long nights"][k], 190)
			b.focus_mode = Control.FOCUS_ALL
			MenuKit.select_tab(b, (k == 1) == long)
			b.pressed.connect(pick.bind(k == 1))
			pair.add_child(b)
			tabs.append(b)
	add_child(faces(6, 96))
	add_child(UiKit.body(("They stand far longer and hit twice as hard, and the shrines stay dark and give nothing back. If you fall, the run is over." if long
			else "All six, one after the other, on one set of hearts. Each shrine on the way gives one heart back. ")
			+ ("" if long else "If you fall, the run is over."), 22))
	var prize: Dictionary = Db.charms().get(SixNights.PRIZE, {})
	if not Charms.owned(save, SixNights.PRIZE):
		add_child(MenuKit.chip("star", "First win: %s. %s" % [str(prize.get("name", "")), str(prize.get("text", ""))], 20, UiKit.ACCENT))
	elif long:
		add_child(MenuKit.chip("star", "A star for each hero who wins, and %d gold the first time" % SixNights.LONG_GOLD_FIRST, 20, UiKit.ACCENT))
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(room)
	var row := UiKit.hbox(28)
	add_child(row)
	for id: String in Db.HERO_IDS:
		var one := UiKit.hbox(10)
		row.add_child(one)
		one.add_child(MenuKit.face(id, 52))
		var best := SixNights.best(save, id, long)
		var l := UiKit.label(Level.format_time(best) if best >= 0.0 else "No win yet", 22, UiKit.OK if best >= 0.0 else UiKit.MUTED)
		one.add_child(l)
		times[id] = l
		if SixNights.best(save, id, true) >= 0.0:
			var star := UiKit.icon_rect("star", 26)
			star.name = "Star"
			one.add_child(star)
	var foot := UiKit.hbox(16)
	add_child(foot)
	var who := UiKit.label("Playing as %s" % str(Db.hero_def(hero_id).get("name", hero_id)), 24)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(who)
	start_button = UiKit.brush_button("START", 38, Vector2(280, 88))
	start_button.focus_mode = Control.FOCUS_ALL
	start_button.pressed.connect(func() -> void: Game.play_nights(hero_id, long))
	foot.add_child(start_button)


func initial_focus() -> Control:
	return start_button


## The six bosses in order; those from `beaten` on are dark. `beaten` 6 shows them all.
static func faces(beaten: int, size_px: int) -> HBoxContainer:
	var row := UiKit.hbox(12)
	row.name = "Faces"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for w in range(1, 7):
		var f := UiKit.portrait(str(WorldMap.BOSS_ART[w]), size_px)
		f.modulate = Color.WHITE if w <= beaten else Color(0.3, 0.27, 0.36)
		row.add_child(f)
	return row
