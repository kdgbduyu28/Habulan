extends GutTest
## FlierBrain: shadow bat transitions.

var _def := {"aggro": 12.0, "attack_range": 6.0, "windup": 0.5, "recover": 1.2}


func test_flier_cycle() -> void:
	assert_eq(FlierBrain.decide("idle", 10.0, 0.0, _def, true), "circle")
	assert_eq(FlierBrain.decide("idle", 10.0, 0.0, _def, false), "idle")
	assert_eq(FlierBrain.decide("circle", 5.0, 1.4, _def, true), "circle", "circles 1.5 s first")
	assert_eq(FlierBrain.decide("circle", 8.0, 2.0, _def, true), "circle", "out of attack range")
	assert_eq(FlierBrain.decide("circle", 5.0, 1.5, _def, true), "windup")
	assert_eq(FlierBrain.decide("windup", 5.0, 0.4, _def, true), "windup")
	assert_eq(FlierBrain.decide("windup", 5.0, 0.5, _def, true), "dive")
	assert_eq(FlierBrain.decide("dive", 1.0, 0.5, _def, true), "dive")
	assert_eq(FlierBrain.decide("dive", 1.0, 0.6, _def, true), "recover")
	assert_eq(FlierBrain.decide("recover", 3.0, 1.1, _def, true), "recover")
	assert_eq(FlierBrain.decide("recover", 3.0, 1.2, _def, true), "circle")
	assert_eq(FlierBrain.decide("dead", 1.0, 9.0, _def, true), "dead")


func test_flier_stagger_to_recover() -> void:
	assert_eq(FlierBrain.decide("stagger", 2.0, 0.5, _def, true), "stagger")
	assert_eq(FlierBrain.decide("stagger", 2.0, 0.6, _def, true), "recover")
