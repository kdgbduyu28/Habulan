extends GutTest
## Profile: the shared player level, XP curve, heart pieces and level bonuses.


func test_xp_curve_values() -> void:
	assert_eq(Profile.xp_to_next(1), 60)
	assert_eq(Profile.xp_to_next(2), 100)
	assert_eq(Profile.xp_to_next(3), 140)


func test_add_xp_multi_level() -> void:
	var p := Profile.new()
	assert_eq(p.add_xp(59), 0)
	assert_eq(p.level, 1)
	# 1 + 60 + 100 + 5: two levels at once, 6 left over toward level 4.
	assert_eq(p.add_xp(1 + 100 + 6), 2)
	assert_eq(p.level, 3)
	assert_eq(p.xp, 6)
	assert_eq(p.add_xp(0), 0)
	assert_eq(p.add_xp(-50), 0)
	assert_eq(p.xp, 6, "zero or negative XP changes nothing")


func test_cap_discards_xp() -> void:
	var p := Profile.new()
	p.add_xp(1000000)
	assert_eq(p.level, Profile.LEVEL_CAP)
	assert_eq(p.xp, 0, "XP past the cap is discarded")
	assert_eq(p.add_xp(500), 0)
	assert_eq(p.level, 24)
	assert_eq(p.xp, 0)
	var r := Profile.from_dict({"level": 99, "xp": 77})
	assert_eq(r.level, 24, "a saved level above the cap is clamped")
	assert_eq(r.xp, 0)


func test_four_pieces_make_container() -> void:
	var p := Profile.new()
	assert_eq(p.max_quarters, 12, "3 hearts to start")
	assert_false(p.add_heart_piece())
	assert_false(p.add_heart_piece())
	assert_false(p.add_heart_piece())
	assert_true(p.add_heart_piece(), "the 4th piece completes a container")
	assert_eq(p.heart_pieces, 0)
	assert_eq(p.max_quarters, 16)
	p.add_container()
	assert_eq(p.max_quarters, 20)
	var r := Profile.from_dict(p.to_dict())
	assert_eq(r.max_quarters, 20)
	assert_eq(r.heart_pieces, 0)


func test_bonuses_per_level() -> void:
	var p := Profile.new()
	assert_eq(p.bonus_stamina(), 0.0)
	assert_eq(p.bonus_focus(), 0.0)
	assert_almost_eq(p.damage_mult(), 1.0, 0.0001)
	p.add_xp(60 + 100)
	assert_eq(p.level, 3)
	assert_almost_eq(p.bonus_stamina(), 10.0, 0.0001)
	assert_almost_eq(p.bonus_focus(), 10.0, 0.0001)
	assert_almost_eq(p.damage_mult(), 1.06, 0.0001)
	assert_eq(p.max_quarters, 12, "levels never add hearts")
