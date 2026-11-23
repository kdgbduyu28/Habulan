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
