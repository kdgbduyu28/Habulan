extends GutTest
## Progress data (logic tests are added with the progress rules).


func test_round_trip() -> void:
	var p := Progress.new()
	p.cleared["1-1"] = true
	p.stars["1-1"] = [true, false, true]
	p.secrets["1-2:cave"] = true
	var r := Progress.from_dict(p.to_dict())
	assert_true(r.cleared["1-1"])
	assert_eq(r.stars["1-1"], [true, false, true])
	assert_true(r.secrets["1-2:cave"])


func test_empty_and_bad_input() -> void:
	var r := Progress.from_dict({"stars": {"1-1": [true]}, "cleared": 5})
	assert_eq(r.stars["1-1"], [true, false, false])
	assert_true(r.cleared.is_empty())


func test_first_stage_unlocked() -> void:
	assert_true(Progress.new().is_unlocked("1-1"))


func test_next_needs_previous_clear() -> void:
	var p := Progress.new()
	assert_false(p.is_unlocked("1-2"))
	p.cleared["1-1"] = true
	assert_true(p.is_unlocked("1-2"))


func test_boss_needs_fourth_stage() -> void:
	var p := Progress.new()
	p.cleared["1-1"] = true
	assert_false(p.is_unlocked("1-B"))
	p.cleared["1-4"] = true
	assert_true(p.is_unlocked("1-B"))


func test_locked_world() -> void:
	assert_false(bool(Db.world(2).get("open", true)))
	var p := Progress.new()
	p.cleared["1-B"] = true
	assert_false(p.is_unlocked("2-1"))


func test_unknown_stage_locked() -> void:
	assert_false(Progress.new().is_unlocked("9-9"))
	assert_false(Progress.new().is_unlocked("nonsense"))


func test_merge_stars_is_or() -> void:
	var p := Progress.new()
	assert_eq(p.merge_stars("1-1", [true, false, true]), 2)
	assert_eq(p.merge_stars("1-1", [true, true, false]), 1)
	assert_eq(p.stars["1-1"], [true, true, true])
	assert_eq(p.star_count("1-1"), 3)


func test_world_stars_sums_stages() -> void:
	var p := Progress.new()
	p.merge_stars("1-1", [true, true, false])
	p.merge_stars("1-2", [true, false, false])
	assert_eq(p.world_stars(1), 3)
	assert_eq(p.world_stars(2), 0)
