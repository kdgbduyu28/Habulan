extends GutTest
## RangedBrain: lantern wisp transitions and light rules.

var _def := {"aggro": 14.0, "attack_range": 12.0, "keep_dist": 7.0, "windup": 0.8, "recover": 2.0}


func test_ranged_keeps_distance() -> void:
	assert_eq(RangedBrain.decide("idle", 13.0, 0.0, _def, true), "drift")
	assert_eq(RangedBrain.decide("drift", 13.0, 3.0, _def, true), "drift", "out of attack range: keeps drifting")
	assert_eq(RangedBrain.decide("drift", 7.0, 0.5, _def, true), "drift", "drifts 1 s first")
	assert_eq(RangedBrain.decide("drift", 7.0, 1.0, _def, false), "drift", "needs to see the hero")
	assert_eq(RangedBrain.decide("drift", 7.0, 1.0, _def, true), "windup")
	assert_eq(RangedBrain.decide("windup", 7.0, 0.8, _def, true), "cast")
	assert_eq(RangedBrain.decide("cast", 7.0, 0.1, _def, true), "cast")
	assert_eq(RangedBrain.decide("cast", 7.0, 0.2, _def, true), "recover")
	assert_eq(RangedBrain.decide("recover", 7.0, 2.0, _def, true), "drift")
	assert_eq(RangedBrain.decide("stagger", 7.0, 0.6, _def, true), "drift")
	assert_eq(RangedBrain.decide("drift", 22.0, 0.0, _def, true), "idle", "gives up far away")


func test_is_lit_sources() -> void:
	assert_false(RangedBrain.is_lit(false, 0.0, 0.0), "dark")
	assert_true(RangedBrain.is_lit(true, 0.0, 0.0), "near a light source")
	assert_true(RangedBrain.is_lit(false, 2.0, 0.0), "after a spark")
	assert_true(RangedBrain.is_lit(false, 0.0, 5.0), "revealed")
