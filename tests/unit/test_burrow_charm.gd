extends GutTest
## World 2 on old saves, the Burrow Charm, and root tunnels in the solver.


func test_beaten_aswang_opens_world2() -> void:
	var s := SaveGame.new()
	for id in ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B"]:
		s.cleared[id] = true
	assert_true(Campaign.is_unlocked(s, "2-1"))
	assert_false(Campaign.is_unlocked(s, "2-2"))
	assert_false(Campaign.is_unlocked(s, "2-B"))


func test_charm_betters_the_dodge() -> void:
	var s := SaveGame.new()
	var before := Loadout.build(s, "totoy")
	s.upgrades[Loadout.BURROW_CHARM] = true
	var after := Loadout.build(s, "totoy")
	assert_gt(after.dodge_mult, before.dodge_mult)


func test_tunnel_pockets_need_the_charm() -> void:
	for id in ["1-1", "1-3", "2-1", "2-2", "2-3", "2-4"]:
		var l := LevelLayout.parse(Db.level(id))
		var at := LayoutValidator.cell_of(l.marker("sec_tunnel"))
		for hero in Db.HERO_IDS:
			var p: Dictionary = Db.hero_def(hero).puzzle
			assert_false((PuzzleSolver.solve(l, p).reached as Dictionary).has(at), "%s %s without" % [id, hero])
			assert_true((PuzzleSolver.solve(l, p, {"has_charm": true}).reached as Dictionary).has(at), "%s %s with" % [id, hero])
