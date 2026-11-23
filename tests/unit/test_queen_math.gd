extends GutTest


func test_phase_switches_at_half() -> void:
	assert_eq(QueenMath.phase_for(1800, 1800), 1)
	assert_eq(QueenMath.phase_for(901, 1800), 1)
	assert_eq(QueenMath.phase_for(900, 1800), 2)
	assert_eq(QueenMath.phase_for(1, 1800), 2)


func test_phase_guards_zero_max() -> void:
	assert_eq(QueenMath.phase_for(0, 0), 1)


func test_phase2_is_25_percent_faster() -> void:
	assert_eq(QueenMath.timer_scale(1, 0.8), 1.0)
	assert_almost_eq(QueenMath.timer_scale(2, 0.8), 0.8, 0.0001)
	assert_almost_eq(QueenMath.speed_scale(2, 0.8), 1.25, 0.0001)
	assert_eq(QueenMath.speed_scale(1, 0.8), 1.0)


func test_fan_angles_centred() -> void:
	var a := QueenMath.fan_angles(1.0, 5, 0.3)
	assert_eq(a.size(), 5)
	assert_almost_eq(a[2], 1.0, 0.0001)
	assert_almost_eq(a[0], 0.4, 0.0001)
	assert_almost_eq(a[4], 1.6, 0.0001)
	assert_eq(QueenMath.fan_angles(0.0, 1, 0.3), [0.0] as Array[float])


func test_dive_dir() -> void:
	var d := QueenMath.dive_dir(Vector2(0, 0), Vector2(300, 400))
	assert_almost_eq(d.length(), 1.0, 0.0001)
	assert_almost_eq(d.x, 0.6, 0.0001)
	assert_eq(QueenMath.dive_dir(Vector2(5, 5), Vector2(5, 5)), Vector2.DOWN)


func test_queen_data() -> void:
	var q := Db.enemy("aswang_queen")
	assert_eq(int(q.hp), 1800)
	assert_eq(int(q.contact), 22)
	assert_eq(int(q.xp), 250)
	assert_eq(float(q.scale), 2.4)
	assert_eq(str(q.rig), "aswang_flier")
	assert_true("aswang" in q.tags)
	assert_almost_eq(float(q.dive_telegraph), 0.7, 0.0001)
	assert_almost_eq(float(q.roar), 1.2, 0.0001)


func test_matriarch_explicit_speeds() -> void:
	var m := Db.enemy("aswang_matriarch")
	assert_eq(float(m.speed), 170.0)
	assert_eq(float(m.lunge_range), 300.0)
	assert_eq(float(m.lunge_speed), 460.0)
	assert_eq(float(m.lunge_cd), 2.5)


func test_boss_x_default_and_override() -> void:
	var l := StageLayout.from_dict({"length": 3200, "end_x": 3100})
	assert_eq(l.boss_x, 3100.0 - StageLayout.BOSS_LEAD)
	var l2 := StageLayout.from_dict({"length": 3200, "end_x": 3100, "boss_x": 2500})
	assert_eq(l2.boss_x, 2500.0)


func test_dialogue_lines_exist() -> void:
	for id in ["pre_boss", "after_boss"]:
		var lines: Array = Db.dialogue().get(id, [])
		assert_gt(lines.size(), 0)
		assert_true(lines[0].has("speaker") and lines[0].has("text"))
