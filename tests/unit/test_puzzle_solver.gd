extends GutTest
## PuzzleSolver: per-hero reachability over puzzle markers, with the three heroes.json blocks.

const HEROES := ["totoy", "nene", "teks"]
const LEGEND := {
	"#": {"piece": "wall"}, ".": {"piece": "floor"}, "T": {"piece": "floor", "h": 2}, " ": null,
}


func _p(hero: String) -> Dictionary:
	return Db.hero_def(hero).get("puzzle", {})


func _lay(grid: Array, markers: Array, links: Array = [], extras_required := false) -> LevelLayout:
	return LevelLayout.parse({
		"id": "t", "legend": LEGEND, "grid": grid, "markers": markers, "links": links,
		"extras_required": extras_required,
	})


func _m(id: String, type: String, col: int, row: int, extra: Dictionary = {}) -> Dictionary:
	var m := {"id": id, "type": type, "at": [col, row]}
	m.merge(extra)
	return m


func _solved(l: LevelLayout, hero: String) -> Dictionary:
	return PuzzleSolver.solve(l, _p(hero))


func _reaches(l: LevelLayout, hero: String, cell: Vector2i) -> bool:
	return (_solved(l, hero).reached as Dictionary).has(cell)


func _has_error(errs: PackedStringArray, text: String) -> bool:
	for e in errs:
		if e.contains(text):
			return true
	return false


## Start at (1,1); a gate at (1,2) holds the exit at (1,3). Row 1 is `row1`.
func _gate_room(row1: String, markers: Array, links: Array) -> LevelLayout:
	var w := row1.length()
	var wall := "#".repeat(w)
	var below := "#.%s" % "#".repeat(w - 2)
	var all: Array = [_m("start", "start", 1, 1), _m("gate", "gate", 1, 2), _m("exit", "exit", 1, 3)]
	all.append_array(markers)
	return _lay([wall, row1, below, below, wall], all, links)


func test_switch_by_each_hero() -> void:
	# Reached cells stop at (2,1); the switch sits 4 cells across the pit.
	var l := _gate_room("#..   .#", [_m("sw", "switch", 6, 1)], [["sw", "gate"]])
	for hero in HEROES:
		var s := _solved(l, hero)
		assert_true((s.active as Dictionary).has("sw"), "%s hits the switch" % hero)
		assert_true((s.reached as Dictionary).has(Vector2i(1, 3)), "%s reaches the exit" % hero)


func test_far_switch_only_nene() -> void:
	var l := _gate_room("#..      .#", [_m("sw", "switch", 9, 1)], [["sw", "gate"]])
	assert_false(_reaches(l, "totoy", Vector2i(1, 3)), "lid 5 is short of 7")
	assert_true(_reaches(l, "nene", Vector2i(1, 3)), "shot 8 reaches 7")
	assert_false(_reaches(l, "teks", Vector2i(1, 3)), "spell 5 is short of 7")


func test_heavy_block_plate_only_totoy() -> void:
	var markers := [
		_m("blk", "block", 3, 1, {"weight": "heavy"}),
		_m("plate", "plate", 5, 1, {"block": "blk"}),
	]
	var l := _gate_room("#.....#", markers, [["plate", "gate"]])
	assert_true(_reaches(l, "totoy", Vector2i(1, 3)))
	assert_false(_reaches(l, "nene", Vector2i(1, 3)))
	assert_false(_reaches(l, "teks", Vector2i(1, 3)))


func test_block_behind_gate_does_not_count() -> void:
	# The light block at (6,1) sits behind gate_a (4,1), which nothing opens.
	var markers := [
		_m("plate", "plate", 2, 1, {"block": "blk"}),
		_m("gate_a", "gate", 4, 1),
		_m("blk", "block", 6, 1, {"weight": "light"}),
	]
	var l := _gate_room("#......#", markers, [["plate", "gate"]])
	for hero in HEROES:
		var s := _solved(l, hero)
		assert_false((s.reached as Dictionary).has(Vector2i(6, 1)), "%s can't get behind gate_a" % hero)
		assert_false((s.active as Dictionary).has("plate"), "%s: the plate stays up" % hero)
		assert_false((s.reached as Dictionary).has(Vector2i(1, 3)))
	# Control: a switch beside the start opens gate_a, and then the block counts.
	markers.append(_m("sw", "switch", 3, 1))
	var l2 := _gate_room("#......#", markers, [["plate", "gate"], ["sw", "gate_a"]])
	for hero in HEROES:
		assert_true(_reaches(l2, hero, Vector2i(1, 3)), "%s, once gate_a opens" % hero)


func test_cracked_wall_only_totoy() -> void:
	var l := _lay(["######", "#....#", "######"], [
		_m("start", "start", 1, 1), _m("wall", "barrier", 3, 1, {"material": "cracked"}),
		_m("exit", "exit", 4, 1),
	])
	assert_true(_reaches(l, "totoy", Vector2i(4, 1)))
	assert_false(_reaches(l, "nene", Vector2i(4, 1)))
	assert_false(_reaches(l, "teks", Vector2i(4, 1)))


func test_wood_barrier_all_heroes() -> void:
	var l := _lay(["######", "#....#", "######"], [
		_m("start", "start", 1, 1), _m("wall", "barrier", 3, 1, {"material": "wood"}),
		_m("exit", "exit", 4, 1),
	])
	for hero in HEROES:
		assert_true(_reaches(l, hero, Vector2i(4, 1)), "%s gets through wood" % hero)


func test_torch_brazier_for_totoy() -> void:
	var with_torch := _gate_room("#.....#", [
		_m("torch", "torch", 3, 1, {"lit": true}), _m("br", "brazier", 5, 1),
	], [["br", "gate"]])
	assert_true(_reaches(with_torch, "totoy", Vector2i(1, 3)), "Totoy carries the lit torch over")
	var no_torch := _gate_room("#.....#", [_m("br", "brazier", 5, 1)], [["br", "gate"]])
	assert_false(_reaches(no_torch, "totoy", Vector2i(1, 3)), "Totoy can't ignite without a torch")
	assert_true(_reaches(no_torch, "nene", Vector2i(1, 3)), "Nene ignites with a spark shot")
	assert_true(_reaches(no_torch, "teks", Vector2i(1, 3)), "Teks ignites with the spark spell")


func test_hidden_path_teks_only_without_trail() -> void:
	var l := _lay(["#######", "#..  .#", "#######"], [
		_m("start", "start", 1, 1), _m("exit", "exit", 5, 1),
		_m("hid", "hidden", 3, 1, {"cells": [[3, 1], [4, 1]], "h": 0}),
	])
	assert_false(_reaches(l, "totoy", Vector2i(5, 1)))
	assert_false(_reaches(l, "nene", Vector2i(5, 1)))
	assert_true(_reaches(l, "teks", Vector2i(5, 1)), "reveal shows the path")


func test_hidden_path_with_trail_all() -> void:
	var l := _lay(["#######", "#..  .#", "#######"], [
		_m("start", "start", 1, 1), _m("exit", "exit", 5, 1),
		_m("hid", "hidden", 3, 1, {"cells": [[3, 1], [4, 1]], "h": 0, "trail": true}),
	])
	for hero in HEROES:
		assert_true(_reaches(l, hero, Vector2i(5, 1)), "%s follows the trail" % hero)


func test_seed_vine_only_nene() -> void:
	# Start on the low floor; the exit is on a 2-level shelf. The seed spot grows a vine north.
	var l := _lay(["#####", "#.TT#", "#..##", "#####"], [
		_m("start", "start", 1, 2), _m("exit", "exit", 3, 1),
		_m("seed", "seed_spot", 2, 2, {"top": 2, "dir": "n"}),
	])
	assert_false(_reaches(l, "totoy", Vector2i(3, 1)))
	assert_true(_reaches(l, "nene", Vector2i(3, 1)))
	assert_false(_reaches(l, "teks", Vector2i(3, 1)))


func test_two_step_chain() -> void:
	# The switch is 10 cells from anything reached before gate_a, so it needs gate_a first.
	var wall := "################"
	var l := _lay([wall, "#..............#", "##############.#", "##############.#", wall], [
		_m("start", "start", 1, 1), _m("blk", "block", 2, 1, {"weight": "light"}),
		_m("plate", "plate", 3, 1, {"block": "blk"}), _m("gate_a", "gate", 4, 1),
		_m("sw", "switch", 13, 1), _m("gate_b", "gate", 14, 2), _m("exit", "exit", 14, 3),
	], [["plate", "gate_a"], ["sw", "gate_b"]])
	for hero in HEROES:
		var s := _solved(l, hero)
		for id in ["plate", "gate_a", "sw", "gate_b"]:
			assert_true((s.active as Dictionary).has(id), "%s: %s" % [hero, id])
		assert_true((s.reached as Dictionary).has(Vector2i(14, 3)), "%s reaches the exit" % hero)


func test_validator_reports_extra_shared() -> void:
	var l := _lay(["######", "#....#", "######"], [
		_m("start", "start", 1, 1), _m("exit", "exit", 4, 1),
		_m("x_totoy", "extra", 3, 1, {"hero": "totoy"}),
	], [], true)
	var errs := LayoutValidator.validate(l)
	assert_true(_has_error(errs, "extra 'x_totoy' for totoy is also collectable by nene"), str(errs))
	assert_true(_has_error(errs, "extra 'x_totoy' for totoy is also collectable by teks"), str(errs))
	assert_true(_has_error(errs, "no extra for nene"))
	assert_true(_has_error(errs, "no extra for teks"))
	assert_false(_has_error(errs, "not collectable by totoy"))


func test_validator_link_target_must_be_gate() -> void:
	var l := _lay(["######", "#....#", "######"], [
		_m("start", "start", 1, 1), _m("exit", "exit", 4, 1), _m("sw", "switch", 2, 1),
		_m("g", "gate", 3, 1),
	], [["sw", "exit"], ["exit", "g"]])
	var errs := LayoutValidator.validate(l)
	assert_true(_has_error(errs, "must end at a gate"), str(errs))
	assert_true(_has_error(errs, "must start at a source"), str(errs))


func test_rope_switch_only_nene() -> void:
	var l := _gate_room("#..   .#", [_m("sw", "switch", 6, 1, {"style": "rope"})], [["sw", "gate"]])
	assert_false(_reaches(l, "totoy", Vector2i(1, 3)), "the lid can't pull a rope")
	assert_true(_reaches(l, "nene", Vector2i(1, 3)))
	assert_false(_reaches(l, "teks", Vector2i(1, 3)), "nor can a spell")


# --- lantern routes (Plan 4 Task 3) ---------------------------------------------------------------


## Start (1,1), exit (5,1) on row 1; row 2 void at (2..4) with a lantern route to a pocket.
func _lantern_room(exit_behind: bool) -> LevelLayout:
	var markers: Array = [
		_m("start", "start", 1, 1),
		_m("route", "hidden", 3, 2, {"lantern": true, "cells": [[2, 2], [3, 2], [4, 2]], "h": 0}),
	]
	var grid: Array
	if exit_behind:
		# The exit sits only past the lantern route: it is on the main path.
		grid = ["#######", "#.#####", "#   ..#", "#######"]
		markers.append(_m("exit", "exit", 5, 2))
		grid[2] = "#.   .#"
	else:
		grid = ["#######", "#.....#", "#.   .#", "#######"]
		markers.append(_m("exit", "exit", 5, 1))
	return _lay(grid, markers)


func test_lantern_route_never_main_path() -> void:
	var side := _lantern_room(false)
	var errs := LayoutValidator.validate(side)
	assert_false(_has_error(errs, "is on the main path"), "a side route is fine: %s" % ", ".join(errs))
	var main := _lantern_room(true)
	var errs2 := LayoutValidator.validate(main)
	assert_true(_has_error(errs2, "lantern route 'route' is on the main path"),
			"the exit must never depend on a lantern route: %s" % ", ".join(errs2))
	assert_true(_has_error(errs2, "exit unreachable for totoy"), "and the other heroes are stuck")
	# Without the lantern (the validator's main checks) no non-revealing hero walks it.
	assert_false((PuzzleSolver.solve(main, _p("nene")).reached as Dictionary).has(Vector2i(3, 2)))


func test_lantern_route_reachable_with_lantern() -> void:
	var l := _lantern_room(false)
	for hero in ["totoy", "nene"]:
		assert_false(_reaches(l, hero, Vector2i(3, 2)), "%s can't cross without the lantern" % hero)
		var lit := PuzzleSolver.solve(l, _p(hero), {"has_lantern": true})
		assert_true((lit.reached as Dictionary).has(Vector2i(3, 2)), "%s crosses with the lantern" % hero)
	assert_true(_reaches(l, "teks", Vector2i(3, 2)), "Teks's reveal works on it too")
	var cut := PuzzleSolver.solve(l, _p("teks"), {"without": {"route": true}})
	assert_false((cut.reached as Dictionary).has(Vector2i(3, 2)), "without drops it")
	var errs := LayoutValidator.validate(l)
	assert_false(_has_error(errs, "can't be reached with the Spirit Lantern"), ", ".join(errs))
	# A lantern route nobody can get to is reported.
	var lost := _lay(["#######", "#.....#", "####  #", "#######"], [
		_m("start", "start", 1, 1), _m("exit", "exit", 5, 1),
		_m("route", "hidden", 4, 3, {"lantern": true, "cells": [[4, 3]], "h": 0}),
	])
	assert_true(_has_error(LayoutValidator.validate(lost), "lantern route 'route' can't be reached"))
	# A hidden extra counts as collectable with the lantern.
	var ex := {"id": "x", "type": "extra", "hero": "totoy", "hidden": true, "at": [1, 1]}
	var solved := PuzzleSolver.solve(l, _p("totoy"))
	assert_false(PuzzleSolver.collectable(l, _p("totoy"), ex, solved))
	assert_true(PuzzleSolver.collectable(l, _p("totoy"), ex, solved, true))


# --- Plan 4 Task 4: posts, levers, the root gate, key gates ---------------------------------


func test_root_gate_any_mode_all_heroes() -> void:
	# Row 1: start, a heavy lever (3,1), a light block (4,1) that slides east onto the plate
	# (5,1) when pushed from (3,1)... the solver only needs the block reachable and light.
	var l := _gate_room("#.......#", [
		_m("lever", "lever", 3, 1, {"weight": "heavy"}),
		_m("blk", "block", 5, 1, {"weight": "light"}),
		_m("plate", "plate", 6, 1, {"block": "blk"}),
	], [["lever", "gate"], ["plate", "gate"]])
	l.marker("gate")["mode"] = "any"
	for hero in HEROES:
		var s := _solved(l, hero)
		assert_true((s.reached as Dictionary).has(Vector2i(1, 3)), "%s gets through the root gate" % hero)
	assert_true((_solved(l, "totoy").active as Dictionary).has("lever"), "Totoy braces the lever")
	assert_false((_solved(l, "nene").active as Dictionary).has("lever"), "Nene can't")
	assert_true((_solved(l, "nene").active as Dictionary).has("plate"), "she uses the block and plate")
	assert_eq(LayoutValidator.validate(l).size(), 0, ", ".join(LayoutValidator.validate(l)))
	# Without the block, only Totoy gets through.
	var only := _gate_room("#.......#", [_m("lever", "lever", 3, 1, {"weight": "heavy"})], [["lever", "gate"]])
	assert_true(_reaches(only, "totoy", Vector2i(1, 3)))
	assert_false(_reaches(only, "teks", Vector2i(1, 3)))
	# Posts: any hero kindles a reached post.
	var post := _gate_room("#.......#", [_m("post", "spirit_lantern_post", 4, 1)], [["post", "gate"]])
	for hero in HEROES:
		assert_true(_reaches(post, hero, Vector2i(1, 3)), "%s kindles the post" % hero)


func test_requires_item_gate_open_in_solver() -> void:
	var l := _gate_room("#...#", [], [])
	l.marker("gate")["requires_item"] = "shrine_key"
	for hero in HEROES:
		assert_true(_reaches(l, hero, Vector2i(1, 3)), "%s: the campaign unlocks enforce the key" % hero)
	assert_eq(LayoutValidator.validate(l).size(), 0, ", ".join(LayoutValidator.validate(l)))
	var plain := _gate_room("#...#", [], [])
	assert_false(_reaches(plain, "totoy", Vector2i(1, 3)), "a gate with no sources and no key stays shut")


# --- Polish Task 4: grid line of sight ----------------------------------------------------------


func test_wall_blocks_shot() -> void:
	# The switch (5,1) is 3 cells from the reached (2,1), behind the wall (3,1).
	var walled := _gate_room("#..#...#", [_m("sw", "switch", 5, 1)], [["sw", "gate"]])
	for hero in HEROES:
		assert_false((_solved(walled, hero).active as Dictionary).has("sw"), "%s can't see through the wall" % hero)
		assert_false(_reaches(walled, hero, Vector2i(1, 3)), "%s: the gate stays shut" % hero)
	# The same switch with the wall gone (void instead): every ranged source reaches it.
	var open := _gate_room("#.. ...#", [_m("sw", "switch", 5, 1)], [["sw", "gate"]])
	for hero in ["totoy", "nene", "teks"]:
		assert_true((_solved(open, hero).active as Dictionary).has("sw"), "%s sees it over the void" % hero)
	assert_eq(PuzzleSolver.line_cells(Vector2i(2, 1), Vector2i(5, 1)),
			[[Vector2i(3, 1)], [Vector2i(4, 1)]], "the cells between, endpoints left out")
	# A switch standing inside a wall cell is inside its collision: no ranged source reaches it.
	var inside := _gate_room("#..  #.#", [_m("sw", "switch", 5, 1)], [["sw", "gate"]])
	for hero in HEROES:
		assert_false((_solved(inside, hero).active as Dictionary).has("sw"), "%s: a switch in a wall" % hero)


func test_low_wall_does_not_block_from_cliff() -> void:
	# From the h2 cliff (1-2, 1) a 3 m wall (4,1) that touches only h0 floors is no higher than
	# the cliff + 1. (A void cell (3,1) keeps the wall off the cliff.)
	var l := _gate_room("#TT #...#", [_m("sw", "switch", 5, 1)], [["sw", "gate"]])
	assert_true(PuzzleSolver.sees(l, Vector2i(2, 1), Vector2i(5, 1)), "over the wall from the cliff")
	assert_true(_reaches(l, "nene", Vector2i(1, 3)), "Nene's shot from the cliff")
	assert_true(_reaches(l, "totoy", Vector2i(1, 3)), "and Totoy's lid")
	# A wall right beside the cliff grows to 3 + 2 m (LevelLayout.wall_top, its collision
	# height), so it blocks the same shot, as the collision box does in game.
	var beside := _gate_room("#TT#...#", [_m("sw", "switch", 5, 1)], [["sw", "gate"]])
	assert_almost_eq(beside.wall_top(3, 1), 5.0, 0.001)
	assert_false(PuzzleSolver.sees(beside, Vector2i(2, 1), Vector2i(5, 1)), "the raised wall blocks")
	# From the floor below the same wall blocks.
	var low := _gate_room("#..#...#", [], [])
	assert_false(PuzzleSolver.sees(low, Vector2i(2, 1), Vector2i(5, 1)), "not from the floor")


func test_closed_gate_blocks_until_open() -> void:
	# sw_far (6,1) is seen from (2,1) only through the cell (3,1) of gate g2; sw_near opens g2.
	var markers := [_m("g2", "gate", 3, 1), _m("sw_far", "switch", 6, 1), _m("sw_near", "switch", 2, 1)]
	var shut := _gate_room("#...  .#", [markers[0], markers[1]], [["sw_far", "gate"]])
	for hero in HEROES:
		assert_false((_solved(shut, hero).active as Dictionary).has("sw_far"), "%s: the closed gate blocks" % hero)
	var tops := PuzzleSolver.closed_tops(shut, {})
	assert_false(PuzzleSolver.sees(shut, Vector2i(2, 1), Vector2i(6, 1), tops), "a closed gate blocks the line")
	assert_true(PuzzleSolver.sees(shut, Vector2i(2, 1), Vector2i(6, 1), {}), "an open one doesn't")
	var opens := _gate_room("#...  .#", markers, [["sw_far", "gate"], ["sw_near", "g2"]])
	for hero in HEROES:
		var s := _solved(opens, hero)
		assert_true((s.active as Dictionary).has("g2"), "%s opens g2 first" % hero)
		assert_true((s.active as Dictionary).has("sw_far"), "%s then sees sw_far" % hero)
		assert_true((s.reached as Dictionary).has(Vector2i(1, 3)), "%s reaches the exit" % hero)


func test_void_does_not_block() -> void:
	# Four cells over the void: void never blocks, and melee (range 1) never needs a line.
	var l := _gate_room("#..   .#", [_m("sw", "switch", 6, 1)], [["sw", "gate"]])
	assert_true(PuzzleSolver.sees(l, Vector2i(2, 1), Vector2i(6, 1)))
	assert_true(_reaches(l, "totoy", Vector2i(1, 3)), "lid 5 over the void")
	assert_true(_reaches(l, "nene", Vector2i(1, 3)), "shot 8 over the void")
	assert_true(_reaches(l, "teks", Vector2i(1, 3)), "spell 5 over the void")
	# A diagonal exactly through a grid corner passes when only one side of it blocks.
	assert_eq(PuzzleSolver.line_cells(Vector2i(1, 1), Vector2i(3, 3)),
			[[Vector2i(2, 1), Vector2i(1, 2)], [Vector2i(2, 2)], [Vector2i(3, 2), Vector2i(2, 3)]])
	var one_side := _lay(["#####", "#.#.#", "#...#", "#...#", "#####"], [])
	assert_true(PuzzleSolver.sees(one_side, Vector2i(1, 1), Vector2i(3, 3)), "one wall at the corner")
	var both := _lay(["#####", "#.#.#", "##..#", "#...#", "#####"], [])
	assert_false(PuzzleSolver.sees(both, Vector2i(1, 1), Vector2i(3, 3)), "walls on both sides of the corner")


# --- Polish Task 5: gust pseudo-source ----------------------------------------------------------


func test_gust_switch_only_teks_in_gust_range() -> void:
	# Reached cells stop at (2,1); a gust-only switch 2 cells across the void.
	var near := _gate_room("#.. .#", [_m("sw", "switch", 4, 1, {"accepts": ["gust"]})], [["sw", "gate"]])
	assert_true(_reaches(near, "teks", Vector2i(1, 3)), "Teks's gust reaches 2 cells")
	assert_false(_reaches(near, "totoy", Vector2i(1, 3)), "nobody else blows wind")
	assert_false(_reaches(near, "nene", Vector2i(1, 3)))
	var far := _gate_room("#..  .#", [_m("sw", "switch", 5, 1, {"accepts": ["gust"]})], [["sw", "gate"]])
	assert_false(_reaches(far, "teks", Vector2i(1, 3)), "3 cells is past the gust (the spark's 5 doesn't count)")
	assert_eq(PuzzleLogic.switch_source("spell", "gust"), PuzzleLogic.GUST)
	assert_eq(PuzzleLogic.switch_source("spell", "spark"), "spell")
	assert_false(PuzzleLogic.switch_accepts({}).has(PuzzleLogic.GUST), "never accepted by default")
