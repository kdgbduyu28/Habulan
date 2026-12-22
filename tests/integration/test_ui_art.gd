extends GutTest
## The art theme: every face, drawing, icon and brush the code asks for exists, and the homepage
## and conversations show the right character.

const ICONS: PackedStringArray = ["journal", "cart", "shield", "gear", "exit", "coin", "wood", "scrap",
	"dust", "dodge", "jump", "lock", "attack", "guard", "aim", "use", "pause", "lid", "slingshot", "card",
	"reveal", "heart", "volume", "screen", "star", "check", "turn"]


func test_every_character_has_a_face() -> void:
	var ids: Array = Db.HERO_IDS.duplicate()
	ids.append_array(Db.enemies().keys())
	ids.append_array(UiKit.NPC_COLORS.keys())
	for id in ids:
		assert_not_null(UiKit.portrait_texture(str(id)), "face for %s" % id)
	for id in Db.HERO_IDS:
		assert_not_null(UiKit.hero_art(id), "drawing for %s" % id)


func test_icons_and_brushes_exist() -> void:
	for id in ICONS:
		assert_not_null(UiKit.icon(id), "icon %s" % id)
	for style in ["red", "gold", "pink", "purple", "green", "blue", "ink", "solid_gold", "solid_red", "panel"]:
		assert_not_null(UiKit.brush(style).texture, "brush %s" % style)


func test_unknown_portrait_falls_back_to_a_letter() -> void:
	assert_null(UiKit.portrait_texture("nobody"))
	var p := UiKit.portrait("nobody", 40)
	add_child_autofree(p)
	assert_eq((p.get_child(0) as Label).text, "N")


func test_every_dialogue_speaker_has_a_picture() -> void:
	for id in Db.dialogue():
		var lines: Variant = Db.dialogue()[id]
		if not lines is Array:
			continue
		for line in lines:
			var who := DialogueBox.portrait_id(line)
			assert_not_null(UiKit.portrait_texture(who), "%s: picture for %s" % [id, who])


func test_dialogue_shows_speaker_count_and_listener() -> void:
	var old := Game.selected_hero
	Game.selected_hero = "nene"
	var box := DialogueBox.new()
	add_child_autofree(box)
	box.play([{"speaker": "Ermitanyo", "text": "Hello"}, {"speaker": "Nene", "portrait": "nene", "text": "Hi"}])
	assert_eq(box._portrait_slot.texture, UiKit.portrait_texture("ermitanyo"))
	assert_eq(box._listener.texture, UiKit.portrait_texture("nene"), "the picked hero listens")
	assert_eq(box._count.text, "1 / 2")
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	tap.button_index = MOUSE_BUTTON_LEFT
	box._on_tap(tap)
	box._on_tap(tap)
	assert_eq(box._count.text, "2 / 2")
	assert_null(box._listener.texture, "a hero never listens to themselves")
	box.skip()
	assert_false(get_tree().paused, "the game runs again")
	Game.selected_hero = old


func test_hero_card_chips_switch_hero() -> void:
	var card := HeroCard.new()
	add_child_autofree(card)
	card.show_hero(null, "totoy")
	assert_eq(card._art.texture, UiKit.hero_art("totoy"))
	watch_signals(card)
	(card.chips["teks"] as Button).pressed.emit()
	assert_signal_emitted_with_parameters(card, "hero_picked", ["teks"])
	card.show_hero(null, "teks")
	assert_eq(card._art.texture, UiKit.hero_art("teks"))
	assert_true(((card.chips["teks"] as Button).get_node("Ring") as Panel).visible)
	assert_false(((card.chips["totoy"] as Button).get_node("Ring") as Panel).visible)


## Browsers have no fallback font: a symbol the game font lacks shows as a broken box.
func test_font_has_every_symbol_the_game_types() -> void:
	var font := UiKit.font()
	for dir in ["res://scripts", "res://data"]:
		_check_glyphs(dir, font)
	pass_test("all symbols found")


func _check_glyphs(dir: String, font: Font) -> void:
	for d in DirAccess.get_directories_at(dir):
		_check_glyphs(dir.path_join(d), font)
	var escape := RegEx.create_from_string("\\\\u([0-9a-fA-F]{4})")
	for f in DirAccess.get_files_at(dir):
		if not (f.ends_with(".gd") or f.ends_with(".json")):
			continue
		for line in FileAccess.get_file_as_string(dir.path_join(f)).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for m in escape.search_all(line):
				var code := m.get_string(1).hex_to_int()
				assert_true(font.has_char(code), "%s: \\u%s is not in the font" % [f, m.get_string(1)])
			for i in line.length():
				var c := line.unicode_at(i)
				if c > 126 and not font.has_char(c):
					fail_test("%s: '%s' is not in the font" % [f, line[i]])
