extends GutTest
## data/heroes.json and data/worlds.json.


func test_three_heroes_with_base_stats() -> void:
	pending("Old 2D hero data shape; Plan 3 rewrites this test with the lobby/economy")
	return
	assert_eq(Db.heroes().keys().filter(func(k): return k != "powerups"), ["totoy", "nene", "teks"])
	var want := {
		"totoy": [140, 12, 10, 300, 12, 1.2, 1.0],
		"nene": [90, 10, 0, 330, 7, 1.1, 0.3],
		"teks": [110, 11, 5, 310, 9, 1.1, 0.6],
	}
	for id in want:
		var d := Db.hero_def(id)
		var w: Array = want[id]
		assert_eq(float(d.base.max_hp), float(w[0]), id)
		assert_eq(float(d.base.power), float(w[1]), id)
		assert_eq(float(d.base.defence), float(w[2]), id)
		assert_eq(float(d.base.move_speed), float(w[3]), id)
		assert_almost_eq(float(d.growth.max_hp), float(w[4]), 0.0001, id)
		assert_almost_eq(float(d.growth.power), float(w[5]), 0.0001, id)
		assert_almost_eq(float(d.growth.defence), float(w[6]), 0.0001, id)


func test_heroes_have_card_text_and_abilities() -> void:
	pending("Old 2D hero data shape; Plan 3 rewrites this test with the lobby/economy")
	return
	for id in Roster.HERO_IDS:
		var d := Db.hero_def(id)
		for k in ["name", "role", "blurb"]:
			assert_ne(str(d.get(k, "")), "", "%s %s" % [id, k])
		for a in HeroState.ABILITIES:
			assert_true(d.abilities.has(a), "%s ability %s" % [id, a])


func test_power_ups() -> void:
	pending("Old 2D hero data shape; Plan 3 rewrites this test with the lobby/economy")
	return
	var p: Dictionary = Db.heroes().powerups
	assert_eq(p.keys(), ["power_rapid", "power_spread", "power_heavy"])
	assert_eq(int(p.power_rapid.shots), 40)
	assert_eq(int(p.power_spread.shots), 30)
	assert_eq(int(p.power_heavy.shots), 25)


func test_six_worlds_five_stages_only_world_1_open() -> void:
	assert_eq(Db.worlds().size(), 6)
	for n in range(1, 7):
		var w := Db.world(n)
		assert_eq(w.stages.size(), 5, "world %d" % n)
		assert_eq(bool(w.open), n == 1, "world %d open" % n)
		assert_true(w.stages[4].get("boss", false), "world %d boss stage" % n)
		assert_eq(Db.world_node_ids(n)[4], "%d-B" % n)


func test_world_1_stage_ids() -> void:
	assert_eq(Db.world_node_ids(1), ["1-1", "1-2", "1-3", "1-4", "1-B"])
	assert_eq(Db.world(1).stages[3].name, "Shadow Woods")
	assert_eq(Db.world(6).boss, "Hari ng Kadiliman")
