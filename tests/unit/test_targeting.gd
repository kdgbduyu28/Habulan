extends GutTest
## Targeting: pick scoring, clockwise cycling, break rules.

const FWD := Vector3(0, 0, -1)


func _c(pos: Vector3, alive := true, vis := true, weak := false) -> Dictionary:
	return {"pos": pos, "alive": alive, "visible": vis, "weak": weak}


func test_picks_in_front_over_behind() -> void:
	var cands := [_c(Vector3(0, 0, 3)), _c(Vector3(0, 0, -6))]
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, cands), 1)


func test_nearest_of_two_in_cone() -> void:
	var cands := [_c(Vector3(0, 0, -9)), _c(Vector3(0, 0, -4))]
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, cands), 1)


func test_weak_point_preferred() -> void:
	var cands := [_c(Vector3(0, 0, -4)), _c(Vector3(0, 0, -7), true, true, true)]
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, cands), 1)


func test_no_candidates_returns_minus_one() -> void:
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, []), -1)


func test_dead_and_far_are_ignored() -> void:
	var cands := [_c(Vector3(0, 0, -3), false), _c(Vector3(0, 0, -16))]
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, cands), -1)


func test_cycle_goes_clockwise_and_wraps() -> void:
	var cands := [_c(Vector3(-5, 0, -5)), _c(Vector3(0, 0, -5)), _c(Vector3(5, 0, -5))]
	var right := Vector3.RIGHT
	var n := Targeting.cycle(Vector3.ZERO, right, cands, 1)
	assert_eq(n, 2)
	assert_eq(Targeting.cycle(Vector3.ZERO, right, cands, n), 0)


func test_cycle_single_target_stays() -> void:
	var cands := [_c(Vector3(0, 0, -5))]
	assert_eq(Targeting.cycle(Vector3.ZERO, Vector3.RIGHT, cands, 0), 0)


func test_break_rules() -> void:
	assert_true(Targeting.should_break(21.0, true, 0.0))
	assert_true(Targeting.should_break(5.0, false, 0.0))
	assert_true(Targeting.should_break(5.0, true, 1.6))
	assert_false(Targeting.should_break(10.0, true, 0.5))


func test_lockon_prefers_enemy_over_switch() -> void:
	var switch := _c(Vector3(0, 0, -4))
	switch["object"] = true
	var enemy := _c(Vector3(0, 0, -6))
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, [switch, enemy]), 1, "enemy wins a near tie")
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, [switch]), 0, "a lone switch can still be locked")


func test_enemy_off_axis_beats_switch_dead_ahead() -> void:
	var switch := _c(Vector3(0, 0, -2))
	switch["object"] = true
	var enemy := _c(Vector3(-9, 0, -6))  # ~56 degrees off axis, far: still inside the cone
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, [switch, enemy]), 1, "any valid enemy beats a switch")
	var cands := [switch, enemy, _c(Vector3(4, 0, -4))]
	assert_ne(Targeting.cycle(Vector3.ZERO, Vector3.RIGHT, cands, 1), 0, "cycling skips the switch while enemies are valid")
	assert_ne(Targeting.cycle(Vector3.ZERO, Vector3.RIGHT, cands, 2), 0)


func test_switch_picked_when_no_enemy() -> void:
	var switch := _c(Vector3(0, 0, -4))
	switch["object"] = true
	var dead := _c(Vector3(0, 0, -3), false)
	var behind := _c(Vector3(0, 0, 4))
	assert_eq(Targeting.pick(Vector3.ZERO, FWD, [dead, behind, switch]), 2, "no valid enemy: the switch is lockable")
