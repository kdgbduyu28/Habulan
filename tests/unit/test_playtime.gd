extends GutTest
## Playtime: the first-time length estimate and the World 1 length targets.


func _hand_layout() -> LevelLayout:
	return LevelLayout.parse({
		"id": "t", "name": "T", "cell": 2.0,
		"legend": {".": {"piece": "floor"}},
		"grid": ["............"],
		"path": [[0, 0], [1, 0], [2, 0], [3, 0], [4, 0], [5, 0], [6, 0], [7, 0], [8, 0], [9, 0]],
		"markers": [
			{"id": "start", "type": "start", "at": [0, 0]},
			{"id": "e1", "type": "enemy", "kind": "forest_imp", "at": [4, 0]},
			{"id": "e2", "type": "enemy", "kind": "forest_imp", "at": [6, 0]},
			{"id": "sw", "type": "switch", "at": [8, 0]},
		],
	})


func test_empty_layout_is_zero() -> void:
	var l := LevelLayout.parse({})
	assert_almost_eq(Playtime.estimate_minutes(l, "totoy"), 0.0, 0.001)


func test_counts_enemies_and_puzzles() -> void:
	var expected := (10.0 * 2.0 / (5.5 / 2.2) + 2.0 * 12.0 + 45.0) / 60.0
	assert_almost_eq(Playtime.estimate_minutes(_hand_layout(), "totoy"), expected, 0.01)


func test_unknown_hero_uses_defaults() -> void:
	assert_almost_eq(Playtime.estimate_minutes(_hand_layout(), "nobody"),
		Playtime.estimate_minutes(_hand_layout(), "totoy"), 0.001)


func test_world1_within_targets() -> void:
	# Red until the World 1 layouts are reworked (plan Tasks 5-7).
	for id in Playtime.targets():
		var l := LevelLayout.load_level(id)
		var t: Array = Playtime.targets()[id]
		for hero in ["totoy", "nene", "teks"]:
			var m := Playtime.estimate_minutes(l, hero)
			assert_true(m >= t[0] and m <= t[1], "%s %s: %.2f min not in %d-%d" % [id, hero, m, t[0], t[1]])


func test_slower_heroes_take_longer_in_combat() -> void:
	assert_gt(Playtime.estimate_minutes(_hand_layout(), "nene"), Playtime.estimate_minutes(_hand_layout(), "totoy"))
	assert_gt(Playtime.estimate_minutes(_hand_layout(), "teks"), Playtime.estimate_minutes(_hand_layout(), "totoy"))
