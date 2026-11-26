extends GutTest
## PuzzleLogic: gate modes, switch timers, plates, accepted sources.


func _states(values: Array) -> Array[bool]:
	var out: Array[bool] = []
	for v in values:
		out.append(bool(v))
	return out


func test_gate_all_and_any() -> void:
	assert_true(PuzzleLogic.gate_open("all", _states([true, true])))
	assert_false(PuzzleLogic.gate_open("all", _states([true, false])))
	assert_true(PuzzleLogic.gate_open("any", _states([false, true])))
	assert_false(PuzzleLogic.gate_open("any", _states([false, false])))


func test_gate_empty_sources_closed() -> void:
	assert_false(PuzzleLogic.gate_open("all", _states([])))
	assert_false(PuzzleLogic.gate_open("any", _states([])))


func test_switch_latch() -> void:
	var s: Array = [true, 0.0]
	for i in 100:
		s = PuzzleLogic.switch_tick(bool(s[0]), float(s[1]), 0.1, 0.0)
	assert_true(bool(s[0]), "hold 0 stays active")


func test_switch_hold_expires() -> void:
	var s: Array = [true, 3.0]
	s = PuzzleLogic.switch_tick(bool(s[0]), float(s[1]), 2.0, 3.0)
	assert_true(bool(s[0]), "still on after 2 s")
	s = PuzzleLogic.switch_tick(bool(s[0]), float(s[1]), 1.01, 3.0)
	assert_false(bool(s[0]), "off after 3.01 s")
	assert_false(bool(PuzzleLogic.switch_tick(false, 0.0, 0.1, 3.0)[0]), "inactive stays inactive")


func test_plate_block_or_stand() -> void:
	assert_false(PuzzleLogic.plate_pressed(false, true, []), "hero alone, stand false")
	assert_true(PuzzleLogic.plate_pressed(false, false, ["light"]), "a light block presses it")
	assert_true(PuzzleLogic.plate_pressed(false, false, ["heavy"]))
	assert_true(PuzzleLogic.plate_pressed(true, true, []), "stand plate takes the hero")
	assert_false(PuzzleLogic.plate_pressed(true, false, []))


func test_accepts_rope_only_shot() -> void:
	var rope := PuzzleLogic.switch_accepts({"style": "rope", "accepts": ["shot"]})
	assert_true(PuzzleLogic.accepts(rope, "shot"))
	assert_false(PuzzleLogic.accepts(rope, "melee"))
	assert_false(PuzzleLogic.accepts(rope, "lid"))
	var post := PuzzleLogic.switch_accepts({})
	for src in ["melee", "lid", "shot", "card", "spell"]:
		assert_true(PuzzleLogic.accepts(post, src), "a post takes %s by default" % src)
	var rope_default := PuzzleLogic.switch_accepts({"style": "rope"})
	assert_eq(rope_default, ["shot"], "a high rope defaults to Nene's shot only")
