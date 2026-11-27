extends GutTest
## AswangBrain: phases, the screech-then-dive loop, recover windows, the phase 2 entry.


func test_phase_thresholds() -> void:
	assert_eq(AswangBrain.phase_for(600, 600), 1)
	assert_eq(AswangBrain.phase_for(397, 600), 1, "above 66 %")
	assert_eq(AswangBrain.phase_for(396, 600), 2, "66 % is phase 2")
	assert_eq(AswangBrain.phase_for(200, 600), 2)
	assert_eq(AswangBrain.phase_for(198, 600), 3, "33 % is phase 3")
	assert_eq(AswangBrain.phase_for(1, 600), 3)
	assert_eq(AswangBrain.phase_for(5, 0), 1, "no max hp: phase 1")
	assert_eq(int(Db.enemy("aswang").hp), 600)
	assert_eq(int(Db.enemy("aswang").poise), 200)
	assert_eq(str(Db.enemy("aswang").brain), "boss_aswang")
	assert_eq(str(Db.enemy("aswang").color), "#3a1f2e")
	assert_eq((Db.enemy("aswang").get("loot", {}) as Dictionary).size(), 0, "drops nothing")
	assert_eq(LevelResult.roll_drops(Db.enemy("aswang"), null), {}, "not even gold")


func test_screech_precedes_dive() -> void:
	assert_eq(AswangBrain.decide(1, "idle", 0.0, 30.0), "idle", "waits out of range")
	assert_eq(AswangBrain.decide(1, "idle", 0.0, 10.0), "stalk")
	assert_eq(AswangBrain.decide(1, "stalk", 1.0, 3.0), "stalk", "circles a while")
	assert_eq(AswangBrain.decide(1, "stalk", AswangBrain.stalk_for(1), 3.0), "screech",
			"never dives straight from stalking: the screech comes first")
	for p in [1, 2, 3]:
		var w := AswangBrain.windup_for(p)
		assert_eq(AswangBrain.decide(p, "screech", w - 0.05, 3.0, p), "screech", "the tell lasts %s s" % w)
		assert_eq(AswangBrain.decide(p, "screech", w, 3.0, p), "dive")
	assert_eq(AswangBrain.windup_for(1), 1.0)
	assert_eq(AswangBrain.windup_for(2), 0.9)
	assert_eq(AswangBrain.windup_for(3), 0.7)
	assert_eq(AswangBrain.decide(1, "screech", 1.1, 3.0, 1, false, 1.25), "screech", "story difficulty lengthens it")
	assert_eq(AswangBrain.decide(1, "dive", 0.3, 3.0, 1, true), "recover", "lands when it arrives")
	assert_eq(AswangBrain.decide(1, "dive", AswangBrain.DIVE_MAX, 3.0), "recover", "or when the dive runs out")
	assert_eq(AswangBrain.decide(1, "stagger", AswangBrain.STAGGER_TIME, 3.0), "recover", "a stagger opens the window")


func test_recover_windows_per_phase() -> void:
	var want := {1: 2.0, 2: 1.6, 3: 1.2}
	for p in want:
		assert_eq(AswangBrain.recover_for(p), want[p])
		assert_eq(AswangBrain.decide(p, "recover", want[p] - 0.05, 3.0, p), "recover", "P%d window" % p)
		assert_eq(AswangBrain.decide(p, "recover", want[p], 3.0, p), "stalk")


func test_p2_entry_douses_then_summons() -> void:
	assert_eq(AswangBrain.decide(2, "stalk", 0.1, 3.0, 1), "douse", "P2 entry first puts out the lanterns")
	assert_eq(AswangBrain.decide(2, "recover", 0.1, 3.0, 1), "douse", "also from the landed window")
	assert_eq(AswangBrain.decide(2, "screech", 0.1, 3.0, 1), "screech", "never mid-tell")
	assert_eq(AswangBrain.decide(2, "dive", 0.1, 3.0, 1), "dive", "never mid-dive")
	assert_eq(AswangBrain.decide(2, "douse", AswangBrain.DOUSE_TIME - 0.05, 3.0, 2), "douse")
	assert_eq(AswangBrain.decide(2, "douse", AswangBrain.DOUSE_TIME, 3.0, 2), "summon_doubles", "then the doubles")
	assert_eq(AswangBrain.decide(2, "summon_doubles", AswangBrain.SUMMON_TIME, 3.0, 2), "stalk")
	assert_eq(AswangBrain.decide(2, "stalk", 0.1, 3.0, 2), "stalk", "played once")
	assert_eq(AswangBrain.decide(3, "stalk", 0.1, 3.0, 2), "summon_doubles", "P3 summons again without a douse")
	assert_eq(AswangBrain.decide(3, "stalk", 0.1, 3.0, 1), "douse", "skipping P2 still douses first")
	assert_eq(AswangBrain.doubles_for(1), 0)
	assert_eq(AswangBrain.doubles_for(2), 2)
	assert_eq(AswangBrain.doubles_for(3), 3)
