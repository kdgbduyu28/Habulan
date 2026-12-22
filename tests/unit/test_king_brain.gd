extends GutTest
## KingBrain: the Duwende King's phases, attack order, damage rules and the pulse.

const FWD := Vector3(0, 0, -1)


func test_phases() -> void:
	assert_eq(KingBrain.phase_for(700, 700), 1)
	assert_eq(KingBrain.phase_for(462, 700), 2)
	assert_eq(KingBrain.phase_for(231, 700), 3)
	assert_eq(KingBrain.phase_for(0, 0), 1)


func test_phase_entries_come_first() -> void:
	assert_eq(KingBrain.decide(2, "stalk", 0.0, 3.0, 1, "sweep"), "summon")
	assert_eq(KingBrain.decide(3, "stalk", 0.0, 3.0, 1, "sweep"), "shrink", "even when phase 2 was skipped")
	assert_eq(KingBrain.decide(3, "stalk", 1.0, 3.0, 3, "pulse"), "pulse")


func test_sweep_needs_reach_and_slam_does_not() -> void:
	assert_eq(KingBrain.decide(1, "stalk", 1.0, 3.0, 1, "sweep"), "wind_sweep")
	assert_eq(KingBrain.decide(1, "stalk", 1.0, 9.0, 1, "sweep"), "stalk")
	assert_eq(KingBrain.decide(1, "stalk", 4.0, 9.0, 1, "sweep"), "wind_slam", "he gives up the chase")
	assert_eq(KingBrain.decide(1, "stalk", 9.0, 30.0, 1, "slam"), "stalk", "never at a hero out of the arena")


func test_every_attack_ends_in_the_open_window() -> void:
	for a in ["sweep", "slam", "gears", "blast"]:
		assert_eq(KingBrain.decide(2, a, 5.0, 3.0, 2, "slam"), "recover", a)
	assert_true(KingBrain.pack_open("recover"))
	assert_false(KingBrain.pack_open("stalk"))


func test_front_and_pack_damage() -> void:
	assert_eq(KingBrain.damage_mult("stalk", FWD, FWD), 0.25)
	assert_eq(KingBrain.damage_mult("stalk", FWD, -FWD), 1.0)
	assert_eq(KingBrain.damage_mult("recover", FWD, -FWD), 3.0)
	assert_eq(KingBrain.damage_mult("recover", FWD, FWD), 0.25, "the front never opens")


func test_what_stops_the_pulse() -> void:
	assert_true(KingBrain.stops_pulse("pulse", true, true, ""))
	assert_true(KingBrain.stops_pulse("pulse", true, false, "spark"))
	assert_false(KingBrain.stops_pulse("pulse", true, false, ""), "a light hit doesn't")
	assert_false(KingBrain.stops_pulse("pulse", false, true, ""), "nor one from the front")
	assert_false(KingBrain.stops_pulse("stalk", true, true, ""))


func test_no_second_squad_while_one_stands() -> void:
	assert_eq(KingBrain.attack_at(2, 3, 0), "summon")
	assert_eq(KingBrain.attack_at(2, 3, 1), "slam")
