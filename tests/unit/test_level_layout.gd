extends GutTest
## LevelLayout: the data/levels/<id>.json parser and grid queries.


func _example() -> Dictionary:
	return {
		"id": "t", "name": "T", "cell": 2.0, "kill_y": -10.0,
		"legend": {
			"#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
			"/": {"piece": "ramp", "dir": "n"}, "_": {"piece": "crawl"}, " ": null,
		},
		"grid": ["#####", "#.^.#", "#####"],
		"markers": [
			{"id": "start", "type": "start", "at": [1, 1], "facing": 0},
			{"id": "exit", "type": "exit", "at": [3, 1]},
		],
		"links": [],
	}


func test_parses_grid_and_heights() -> void:
	var l := LevelLayout.parse(_example())
	assert_eq(l.errors.size(), 0)
	assert_eq(l.width, 5)
	assert_eq(l.depth, 3)
	assert_eq(l.cell_at(2, 1), {"piece": "floor", "h": 1, "dir": ""})
	assert_eq(l.cell_at(0, 0).piece, "wall")


func test_out_of_bounds_is_void() -> void:
	var l := LevelLayout.parse(_example())
	assert_eq(l.cell_at(-1, 0), {})
	assert_eq(l.cell_at(9, 9), {})


func test_world_pos_centres_cell_and_uses_floor_height() -> void:
	var l := LevelLayout.parse(_example())
	assert_eq(l.world_pos(2, 1), Vector3(5.0, 1.0, 3.0))
	assert_eq(l.world_pos(1, 1), Vector3(3.0, 0.0, 3.0))
	assert_eq(l.world_pos(1, 1, 2), Vector3(3.0, 2.0, 3.0))


func test_unknown_legend_char_is_an_error() -> void:
	var d := _example()
	d["grid"] = ["#####", "#.X.#", "#####"]
	var l := LevelLayout.parse(d)
	assert_eq(l.errors.size(), 1)
	assert_string_contains(l.errors[0], "X")
	assert_string_contains(l.errors[0], "row 1")
	assert_string_contains(l.errors[0], "col 2")
	assert_eq(l.cell_at(2, 1), {})


func test_marker_outside_grid_is_an_error() -> void:
	var d := _example()
	(d["markers"] as Array).append({"id": "far", "type": "checkpoint", "at": [9, 9]})
	var l := LevelLayout.parse(d)
	assert_eq(l.errors.size(), 1)
	assert_string_contains(l.errors[0], "far")


func test_duplicate_marker_id_is_an_error() -> void:
	var d := _example()
	(d["markers"] as Array).append({"id": "start", "type": "checkpoint", "at": [2, 1]})
	var l := LevelLayout.parse(d)
	assert_eq(l.errors.size(), 1)
	assert_string_contains(l.errors[0], "start")


func test_markers_of_keeps_order() -> void:
	var d := _example()
	(d["markers"] as Array).append({"id": "a", "type": "enemy", "kind": "forest_imp", "at": [1, 1]})
	(d["markers"] as Array).append({"id": "b", "type": "enemy", "kind": "forest_imp", "at": [3, 1]})
	var l := LevelLayout.parse(d)
	var ids: Array = l.markers_of("enemy").map(func(m): return m.id)
	assert_eq(ids, ["a", "b"])
	assert_eq(l.marker("exit").type, "exit")
	assert_eq(l.marker("nope"), {})


func test_void_piece_and_null_entry_are_void() -> void:
	var d := _example()
	(d["legend"] as Dictionary)["v"] = {"piece": "void"}
	d["grid"] = ["#v #"]
	d["markers"] = []
	var l := LevelLayout.parse(d)
	assert_eq(l.errors.size(), 0)
	assert_eq(l.cell_at(1, 0), {})
	assert_eq(l.cell_at(2, 0), {})
	assert_false(l.is_walkable(1, 0))


func test_ragged_rows_count_as_void() -> void:
	var d := _example()
	d["grid"] = ["#...", "#"]
	d["markers"] = []
	var l := LevelLayout.parse(d)
	assert_eq(l.width, 4)
	assert_eq(l.cell_at(3, 1), {})


func test_is_walkable() -> void:
	var d := _example()
	d["grid"] = ["#./_"]
	d["markers"] = []
	var l := LevelLayout.parse(d)
	assert_false(l.is_walkable(0, 0))
	assert_true(l.is_walkable(1, 0))
	assert_true(l.is_walkable(2, 0))
	assert_eq(l.cell_at(2, 0).dir, "n")
	assert_true(l.is_walkable(3, 0))
	assert_false(l.is_walkable(9, 0))


func test_odd_input_reports_errors_without_crashing() -> void:
	var l := LevelLayout.parse({})
	assert_gt(l.errors.size(), 0)
	assert_eq(l.width, 0)
	assert_eq(l.cell_at(0, 0), {})
	var odd := LevelLayout.parse({"legend": 5, "grid": "x", "markers": [3, {"type": "start"}], "links": ["a"]})
	assert_gt(odd.errors.size(), 0)


func test_dev_room_file_parses_clean() -> void:
	var l := LevelLayout.parse(Db.level("dev-room"))
	assert_eq(l.errors, PackedStringArray())
	assert_eq(l.id, "dev-room")
	assert_eq(l.markers_of("start").size(), 1)


func test_ladder_cells_keep_base_and_default_it_to_zero() -> void:
	var d := _example()
	(d["legend"] as Dictionary)["H"] = {"piece": "ladder", "h": 2, "base": 1}
	(d["legend"] as Dictionary)["L"] = {"piece": "ladder", "h": 2}
	d["grid"] = ["HL."]
	d["markers"] = []
	var l := LevelLayout.parse(d)
	assert_eq(l.errors.size(), 0)
	assert_eq(l.cell_at(0, 0), {"piece": "ladder", "h": 2, "dir": "", "base": 1})
	assert_eq(l.cell_at(1, 0).base, 0)
	assert_false(l.cell_at(2, 0).has("base"))
