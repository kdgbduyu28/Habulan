extends GutTest
## LayoutValidator: structure checks and reachability.


func _legend() -> Dictionary:
	return {
		"#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
		"T": {"piece": "floor", "h": 2},
		"H": {"piece": "ladder", "h": 2}, " ": null,
	}


func _level(grid: Array, markers: Array, links: Array = []) -> LevelLayout:
	return LevelLayout.parse({
		"id": "t", "legend": _legend(), "grid": grid, "markers": markers, "links": links,
		"extras_required": false,
	})


func _start(col: int = 1, row: int = 1) -> Dictionary:
	return {"id": "start", "type": "start", "at": [col, row]}


func _exit(col: int, row: int = 1) -> Dictionary:
	return {"id": "exit", "type": "exit", "at": [col, row]}


func _has_error(errs: PackedStringArray, text: String) -> bool:
	for e in errs:
		if e.contains(text):
			return true
	return false


func test_valid_room_has_no_errors() -> void:
	var l := _level(["#####", "#.^.#", "#####"], [_start(), _exit(3)])
	assert_eq(LayoutValidator.validate(l), PackedStringArray())


func test_missing_start() -> void:
	var l := _level(["#####", "#...#", "#####"], [_exit(3)])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "start")


func test_two_starts() -> void:
	var second := {"id": "start2", "type": "start", "at": [2, 1]}
	var l := _level(["#####", "#...#", "#####"], [_start(), second, _exit(3)])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "exactly one start")


func test_missing_exit() -> void:
	var l := _level(["#####", "#...#", "#####"], [_start()])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "exit")


func test_marker_on_wall_is_an_error() -> void:
	var l := _level(["#####", "#...#", "#####"],
			[_start(), _exit(3), {"id": "cp", "type": "checkpoint", "at": [0, 0]}])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "cp")
	assert_string_contains(errs[0], "walkable")


func test_link_to_unknown_id_is_an_error() -> void:
	var l := _level(["#####", "#...#", "#####"], [_start(), _exit(3)], [["exit", "ghost"]])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "ghost")


func test_two_level_cliff_blocks_reachability() -> void:
	var l := _level(["#####", "#..T#", "#####"], [_start(), _exit(3)])
	assert_true(_has_error(LayoutValidator.validate(l), "exit unreachable"))


func test_ladder_makes_cliff_reachable() -> void:
	var l := _level(["######", "#.HT.#", "######"], [_start(), _exit(4)])
	assert_eq(LayoutValidator.validate(l), PackedStringArray())


func test_ladder_base_limits_where_it_can_be_entered() -> void:
	var d := {
		"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}, "T": {"piece": "floor", "h": 2},
				"H": {"piece": "ladder", "h": 1, "base": 1}},
		"grid": ["#####", "#.HT#", "#####"],
		"markers": [_start(), _exit(3)],
		"extras_required": false,
	}
	var errs := LayoutValidator.validate(LevelLayout.parse(d))
	assert_true(_has_error(errs, "exit unreachable"))


func test_one_level_ledge_is_climbable() -> void:
	var l := _level(["####", "#.^#", "####"], [_start(), _exit(2)])
	var seen := LayoutValidator.reachable(l, Vector2i(1, 1))
	assert_true(seen.has(Vector2i(2, 1)))
	assert_eq(LayoutValidator.validate(l), PackedStringArray())


func test_dropping_down_is_allowed() -> void:
	var l := _level(["####", "#T.#", "####"], [_start(), _exit(2)])
	assert_true(LayoutValidator.reachable(l, Vector2i(1, 1)).has(Vector2i(2, 1)))
	assert_false(LayoutValidator.reachable(l, Vector2i(2, 1)).has(Vector2i(1, 1)))


func test_walls_and_void_are_never_entered() -> void:
	var l := _level(["#.#", "# #", "#.#"], [])
	var seen := LayoutValidator.reachable(l, Vector2i(1, 0))
	assert_eq(seen.size(), 1)


func test_marker_with_bad_at_does_not_crash() -> void:
	var l := _level(["####", "#..#", "####"],
			[_start(), _exit(2), {"id": "bad", "type": "enemy", "at": "nope"}])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "bad")


func test_closed_gate_makes_exit_unreachable_per_hero() -> void:
	var gate := {"id": "g", "type": "gate", "at": [2, 1]}
	var l := _level(["#####", "#...#", "#####"], [_start(), gate, _exit(3)])
	var errs := LayoutValidator.validate(l)
	assert_false(_has_error(errs, "exit unreachable:"), "the Plan 1 check ignores gates")
	for hero in ["totoy", "nene", "teks"]:
		assert_true(_has_error(errs, "exit unreachable for %s: 'exit' at [3, 1]" % hero), str(errs))


func test_extras_required_defaults_true() -> void:
	var l := LevelLayout.parse({"legend": _legend(), "grid": ["#####", "#...#", "#####"],
			"markers": [_start(), _exit(3)]})
	assert_true(l.extras_required)
	assert_true(_has_error(LayoutValidator.validate(l), "no extra for totoy"))


func test_trail_hidden_path_counts_for_plain_exit_check() -> void:
	var grid := ["#######", "#.   .#", "#######"]
	var hid := {"id": "hid", "type": "hidden", "cells": [[2, 1], [3, 1], [4, 1]], "h": 0, "at": [2, 1]}
	var errs := LayoutValidator.validate(_level(grid, [_start(), _exit(5), hid]))
	assert_true(_has_error(errs, "exit unreachable"), "no trail: the gap is void for everyone")
	hid["trail"] = true
	errs = LayoutValidator.validate(_level(grid, [_start(), _exit(5), hid]))
	assert_eq(errs, PackedStringArray(), "a trail platform is always solid")


func test_bridge_counts_as_walkable() -> void:
	var legend := _legend()
	legend["="] = {"piece": "bridge", "dir": "e"}
	legend["~"] = {"piece": "water"}
	var markers := [_start(1, 1), _exit(5, 1)]
	var bridged := LevelLayout.parse({"id": "t", "legend": legend, "grid": ["#######", "#.===.#", "#######"],
			"markers": markers, "extras_required": false})
	assert_eq(bridged.errors.size(), 0, "bridge and water are known pieces")
	assert_true(bridged.is_walkable(2, 1))
	assert_eq(LayoutValidator.validate(bridged).size(), 0, "the bridge carries the path to the exit")
	var wet := LevelLayout.parse({"id": "t", "legend": legend, "grid": ["#######", "#.~~~.#", "#######"],
			"markers": markers, "extras_required": false})
	assert_false(wet.is_walkable(2, 1), "water is not walkable")
	assert_true(_has_error(LayoutValidator.validate(wet), "exit unreachable"), "water blocks like void")
	var decor := LevelLayout.parse({"id": "t", "legend": legend, "grid": ["#######", "#.===.#", "#######"],
			"markers": [_start(1, 1), _exit(5, 1), {"id": "h", "type": "hut", "at": [0, 0]},
					{"id": "r", "type": "rock", "at": [3, 1]}, {"id": "far", "type": "log", "at": [9, 9]}],
			"extras_required": false})
	var errs := LayoutValidator.validate(decor)
	assert_eq(errs.size(), 1, "decor only needs to be in the grid: %s" % ", ".join(errs))
	assert_true(_has_error(errs, "'far' at [9, 9] is outside the grid"))


# --- Polish Task 5: ladder steps, markers outside the grid ---------------------------------------


func _ladder_level(legend: Dictionary, row: String, exit_col: int) -> PackedStringArray:
	legend["#"] = {"piece": "wall"}
	var wall := "#".repeat(row.length())
	return LayoutValidator.validate(LevelLayout.parse({"id": "t", "legend": legend,
			"grid": [wall, row, wall], "markers": [_start(), _exit(exit_col)], "extras_required": false}))


func test_ladder_steps_to_top_plus_one() -> void:
	# Climb the h2 ladder, then step up the one-level ledge onto the h3 floor.
	var errs := _ladder_level({".": {"piece": "floor"}, "H": {"piece": "ladder", "h": 2},
			"3": {"piece": "floor", "h": 3}}, "#.H3#", 3)
	assert_eq(errs, PackedStringArray(), "top + 1 is a ledge: %s" % ", ".join(errs))
	var too_high := _ladder_level({".": {"piece": "floor"}, "H": {"piece": "ladder", "h": 2},
			"4": {"piece": "floor", "h": 4}}, "#.H4#", 3)
	assert_true(_has_error(too_high, "exit unreachable"), "top + 2 is not")


func test_ladder_drops_below_base() -> void:
	# From the h2 cliff onto a ladder that starts at 2, then drop off it to the h0 floor.
	var errs := _ladder_level({"T": {"piece": "floor", "h": 2}, "L": {"piece": "ladder", "h": 1, "base": 2},
			".": {"piece": "floor"}}, "#TL.#", 3)
	assert_eq(errs, PackedStringArray(), "a drop below the base: %s" % ", ".join(errs))


func test_ladder_to_ladder_uses_real_heights() -> void:
	# A spans 4-5 and B 5-6: they meet at 5 (raw h 1 and 1 never would).
	var legend := {"4": {"piece": "floor", "h": 4}, "A": {"piece": "ladder", "h": 1, "base": 4},
			"B": {"piece": "ladder", "h": 1, "base": 5}, "6": {"piece": "floor", "h": 6}}
	var errs := _ladder_level(legend, "#4AB6#", 4)
	assert_eq(errs, PackedStringArray(), "ladder to ladder: %s" % ", ".join(errs))
	# A spans 0-2 and C 3-4 (raw h 2 and 1 looked connected): there is a gap between them.
	var gap := {".": {"piece": "floor"}, "A": {"piece": "ladder", "h": 2},
			"C": {"piece": "ladder", "h": 1, "base": 3}, "5": {"piece": "floor", "h": 5}}
	assert_true(_has_error(_ladder_level(gap, "#.AC5#", 4), "exit unreachable"), "no shared height")


func test_marker_outside_grid_one_error() -> void:
	var l := _level(["#####", "#...#", "#####"], [_start(), _exit(3),
			{"id": "far_imp", "type": "enemy", "at": [9, 9]},
			{"id": "far_lever", "type": "lever", "at": [9, 1]}])
	var errs := LayoutValidator.validate(l)
	assert_eq(errs.size(), 2, "one error per marker: %s" % ", ".join(errs))
	assert_true(_has_error(errs, "'far_imp' at [9, 9] is outside the grid"))
	assert_true(_has_error(errs, "'far_lever' at [9, 1] is outside the grid"))


func test_hut_on_floor_rejected() -> void:
	var on_wall := _level(["#####", "#...#", "#####"], [_start(), _exit(3),
			{"id": "h", "type": "hut", "at": [2, 0]}])
	assert_eq(LayoutValidator.validate(on_wall), PackedStringArray(), "a hut on a wall cell is fine")
	var on_floor := _level(["#####", "#...#", "#####"], [_start(), _exit(3),
			{"id": "h", "type": "hut", "at": [2, 1]}])
	var errs := LayoutValidator.validate(on_floor)
	assert_eq(errs.size(), 1, ", ".join(errs))
	assert_true(_has_error(errs, "hut 'h' covers walkable cell [2, 1]"))
	# A size-2 hut covers four cells: each non-wall one is reported.
	var big := _level(["######", "#....#", "######"], [_start(), _exit(4),
			{"id": "big", "type": "hut", "size": 2, "at": [2, 0]}])
	var big_errs := LayoutValidator.validate(big)
	assert_true(_has_error(big_errs, "hut 'big' covers walkable cell [2, 1]"))
	assert_true(_has_error(big_errs, "hut 'big' covers walkable cell [3, 1]"))
	assert_false(_has_error(big_errs, "[2, 0]"), "the wall cells are fine")


# --- Plan 4 fix round: key items, encounters, source cells, boss rewards ------------------------


func _fix_level(grid: Array, markers: Array, links: Array = []) -> LevelLayout:
	return LevelLayout.parse({"id": "t", "legend": _legend(), "grid": grid, "markers": markers,
			"links": links, "extras_required": false})


func test_key_item_must_be_on_main_path() -> void:
	# A one-cell corridor: the key at (4,1) stands between the start and the exit.
	var on := _fix_level(["#######", "#.....#", "#######"], [_start(1, 1), _exit(5, 1),
			{"id": "key", "type": "key_item", "item": "shrine_key", "at": [4, 1]}])
	assert_eq(LayoutValidator.validate(on).size(), 0, ", ".join(LayoutValidator.validate(on)))
	# A side pocket: every hero can leave without it.
	var side := _fix_level(["#######", "#.....#", "#.#####", "#######"], [_start(1, 1), _exit(5, 1),
			{"id": "key", "type": "key_item", "item": "shrine_key", "at": [1, 2]}])
	var errs := LayoutValidator.validate(side)
	for hero in ["totoy", "nene", "teks"]:
		assert_true(_has_error(errs, "key 'key' can be skipped by %s" % hero), ", ".join(errs))
	# Behind a gate nobody opens: not on the main path.
	var shut := _fix_level(["#######", "#.....#", "#.#####", "#.#####", "#######"], [_start(1, 1), _exit(5, 1),
			{"id": "g", "type": "gate", "at": [1, 2]},
			{"id": "key", "type": "key_item", "item": "shrine_key", "at": [1, 3]}])
	assert_true(_has_error(LayoutValidator.validate(shut), "key 'key' is not on the main path for totoy"))
	# A boss reward key is exempt (it appears on the boss's death).
	var boss := _fix_level(["#######", "#.....#", "#.#####", "#######"], [_start(1, 1), _exit(5, 1),
			{"id": "a", "type": "enemy", "kind": "aswang", "at": [3, 1]},
			{"id": "key", "type": "key_item", "item": "spirit_lantern", "hidden_until_boss": true, "at": [1, 2]}])
	assert_eq(LayoutValidator.validate(boss).size(), 0, ", ".join(LayoutValidator.validate(boss)))


func test_hidden_until_boss_needs_aswang() -> void:
	var l := _fix_level(["#######", "#.....#", "#######"], [_start(1, 1), _exit(5, 1),
			{"id": "late", "type": "exit", "hidden_until_boss": true, "at": [4, 1]},
			{"id": "h", "type": "heart", "hidden_until_boss": true, "at": [3, 1]}])
	var errs := LayoutValidator.validate(l)
	assert_true(_has_error(errs, "exit 'late' is hidden_until_boss but the level has no boss"))
	assert_true(_has_error(errs, "heart 'h' is hidden_until_boss"))


func test_encounter_enemies_reachable_and_plain_gates() -> void:
	var markers := [_start(1, 1), _exit(5, 1),
		{"id": "g", "type": "gate", "at": [3, 1]},
		{"id": "imp_ok", "type": "enemy", "kind": "forest_imp", "at": [4, 1]},
		{"id": "imp_far", "type": "enemy", "kind": "forest_imp", "at": [1, 3]},
		{"id": "bat", "type": "enemy", "kind": "shadow_bat", "at": [1, 3]},
		{"id": "lock", "type": "gate", "at": [1, 2]},
		{"id": "enc", "type": "encounter", "enemies": ["imp_ok", "bat"], "gates": ["g"], "at": [2, 1]},
	]
	var grid := ["#######", "#.....#", "#.#####", "#.#####", "#######"]
	var ok := _fix_level(grid, markers)
	assert_eq(LayoutValidator.validate(ok).size(), 0, "a flier may wait out of reach: %s" % ", ".join(LayoutValidator.validate(ok)))
	var bad_markers := markers.duplicate(true)
	bad_markers[7] = {"id": "enc", "type": "encounter", "enemies": ["imp_far"], "gates": ["g"], "at": [2, 1]}
	var errs := LayoutValidator.validate(_fix_level(grid, bad_markers))
	assert_true(_has_error(errs, "encounter 'enc' enemy 'imp_far' can't be reached by totoy"), ", ".join(errs))
	for field in [{"flag": "x"}, {"requires_item": "shrine_key"}, {"style": "bridge"}]:
		var m2 := markers.duplicate(true)
		(m2[2] as Dictionary).merge(field)
		assert_true(_has_error(LayoutValidator.validate(_fix_level(grid, m2)), "gate 'g' can't also have"),
				"rejects %s" % str(field))


func test_lever_and_post_cells() -> void:
	var l := _fix_level(["#######", "#.. ..#", "#######"], [_start(1, 1), _exit(5, 1),
			{"id": "lv", "type": "lever", "at": [0, 1]},
			{"id": "p_ok", "type": "spirit_lantern_post", "at": [2, 1]},
			{"id": "p_void", "type": "spirit_lantern_post", "at": [3, 1]}])
	var errs := LayoutValidator.validate(l)
	assert_false(_has_error(errs, "lever 'lv'"), "a lever may sit on a wall cell")
	assert_false(_has_error(errs, "p_ok"))
	assert_true(_has_error(errs, "spirit_lantern_post 'p_void' at [3, 1] must be on a walkable or wall cell"))


# --- World 1 level pass: puzzle hints ----------------------------------------------------------


func _hint_level(markers: Array, required: bool = true) -> LevelLayout:
	return LevelLayout.parse({"id": "t", "legend": _legend(),
			"grid": ["##########", "#........#", "##########"],
			"markers": [_start(1, 1), _exit(8)] + markers, "links": [],
			"extras_required": false, "hints_required": required})


func test_unhinted_switch_fails() -> void:
	var errs := LayoutValidator.validate(_hint_level([{"id": "sw", "type": "switch", "at": [4, 1]}]))
	assert_true(_has_error(errs, "puzzle 'sw' has no hint within 3 cells"), ", ".join(errs))


func test_hint_within_3_ok() -> void:
	var errs := LayoutValidator.validate(_hint_level([{"id": "sw", "type": "switch", "at": [5, 1]},
			{"id": "h1", "type": "hint", "kind": "glow", "at": [2, 1]}]))
	assert_false(_has_error(errs, "has no hint"), ", ".join(errs))
	var far := LayoutValidator.validate(_hint_level([{"id": "sw", "type": "switch", "at": [6, 1]},
			{"id": "h1", "type": "hint", "kind": "glow", "at": [2, 1]}]))
	assert_true(_has_error(far, "puzzle 'sw' has no hint"), "4 cells away is too far")


func test_secret_switch_needs_no_hint() -> void:
	var errs := LayoutValidator.validate(_hint_level([
			{"id": "sw", "type": "switch", "secret": true, "at": [4, 1]}]))
	assert_false(_has_error(errs, "has no hint"), ", ".join(errs))


func test_unknown_hint_kind_fails_even_when_not_required() -> void:
	for required in [true, false]:
		var errs := LayoutValidator.validate(_hint_level([{"id": "sw", "type": "switch", "at": [4, 1]},
				{"id": "h1", "type": "hint", "kind": "sparkle", "at": [3, 1]}], required))
		assert_true(_has_error(errs, "hint 'h1' has unknown kind 'sparkle'"), ", ".join(errs))
	var ok := LayoutValidator.validate(_hint_level([{"id": "sw", "type": "switch", "at": [4, 1]},
			{"id": "h1", "type": "hint", "kind": "prints", "at": [3, 1]}], false))
	assert_false(_has_error(ok, "unknown kind"), ", ".join(ok))


func test_hints_not_required_by_default() -> void:
	var errs := LayoutValidator.validate(_hint_level([{"id": "sw", "type": "switch", "at": [4, 1]}], false))
	assert_false(_has_error(errs, "has no hint"), ", ".join(errs))


func test_a_pit_with_no_way_out_is_an_error() -> void:
	# A step up, a second one, then a drop of two into a walled yard.
	var grid := ["########", "#.^T..##", "#.######", "########"]
	var errs := LayoutValidator.validate(_level(grid, [_start(), _exit(1, 2)]))
	assert_true(_has_error(errs, "but not from there to the exit"), str(errs))
	var stairs := ["########", "#.^T^.##", "#.######", "########"]
	assert_eq(LayoutValidator.validate(_level(stairs, [_start(), _exit(1, 2)])), PackedStringArray())
