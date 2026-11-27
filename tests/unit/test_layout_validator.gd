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
