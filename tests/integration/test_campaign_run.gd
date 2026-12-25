extends GutTest
## One save taken through the whole story in order, without the action: levels unlock, story quests
## hand over to the next one, the player grows about as fast as the levels ask, and the ending comes.

const Ending := preload("res://scripts/worlds/w6/ending.gd")


## Clears `id` the way a first visit does: kills, chests, pickups and the hero's extra.
func _play(save: SaveGame, id: String, thorough: bool) -> void:
	var l := LevelLayout.load_level(id)
	var r := LevelResult.make(id, "totoy")
	r.outcome = "clear"
	for m in l.data.markers:
		match str(m.type):
			"enemy":
				var def := Db.enemy(str(m.kind))
				r.add_kill(str(m.kind), int(float(def.get("xp", 0)) * (2.5 if m.get("elite", false) else 1.0)))
			"key_item":
				r.add_key_item(str(m.item))
			"chest":
				if thorough or not m.get("secret", false):
					r.add_contents(m.get("contents", {}))
					if m.get("secret", false):
						r.add_secret(str(m.id))
			"extra":
				if thorough and str(m.get("hero", "")) == "totoy":
					r.add_extra(str(m.id), m.get("reward", {}))
	r.apply(save)
	QuestBook.record(save, r)


func _run(save: SaveGame, thorough: bool, say := false) -> void:
	QuestBook.refresh(save)
	for w in range(1, Campaign.WORLDS + 1):
		for d in Campaign.levels(w):
			var id := str(d.id)
			if save.cleared.has(id):
				continue
			assert_eq(Campaign.next_level(save), id, "the map points at " + id)
			var want := int(d.get("recommended", 1))
			assert_gte(save.profile.level, want - 1, "%s asks for level %d" % [id, want])
			if say:
				gut.p("%s  level %d (asks %d)  gold %d" % [id, save.profile.level, want, save.wallet.gold])
			_play(save, id, thorough)
			var q := ""
			for k in Db.quests():
				var def: Dictionary = Db.quests()[k]
				if str(def.kind) == "main" and str(def.goal.get("level", "")) == id:
					q = str(k)
			assert_false(QuestBook.claim(save, q).is_empty(), "%s is finished by %s" % [q, id])
			save = SaveGame.from_dict(JSON.parse_string(JSON.stringify(save.to_dict())))
	assert_eq(Campaign.next_level(save), "", "nothing left on the map")
	assert_true(Ending.is_due(save), "the ending plays")
	for i in WorldPacks.every_item():
		assert_true(save.upgrades.has(i), "the story gives " + str(i))
	if say:
		gut.p("end  level %d  gold %d" % [save.profile.level, save.wallet.gold])


func test_story_from_a_new_save() -> void:
	_run(SaveGame.new(), false, true)


func test_story_by_someone_who_looks_everywhere() -> void:
	_run(SaveGame.new(), true, true)


## A save from version 0.6.0, when the game ended with the Duwende King.
func test_an_old_save_goes_on_to_world_3() -> void:
	var save := SaveGame.new()
	QuestBook.refresh(save)
	for w in [1, 2]:
		for d in Campaign.levels(w):
			_play(save, str(d.id), false)
	for i in range(1, 13):
		QuestBook.claim(save, "m%d" % i if Db.quests().has("m%d" % i) else "m%02d" % i)
	var old := save.to_dict()
	var kept: Dictionary = old.duplicate(true)
	# What 0.6.0 didn't know about.
	for k in (kept.wallet as Dictionary).keys():
		if k in ["sacred_sap", "echo_fragments"]:
			kept.wallet.erase(k)
	for k in (kept.quests as Dictionary).keys():
		if not k in Array(range(1, 13)).map(func(n): return "m%d" % n) and str(k).begins_with("m"):
			kept.quests.erase(k)
	var again := SaveGame.from_dict(JSON.parse_string(JSON.stringify(kept)))
	assert_eq(again.cleared.size(), 12)
	assert_eq(again.profile.level, save.profile.level)
	assert_eq(Campaign.next_level(again), "3-1")
	_run(again, false)
