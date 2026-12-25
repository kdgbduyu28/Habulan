extends GutTest
## Ordinary enemies in a group start their attacks one after another; a guardian lets a blow finish.

var level: Level


func before_each() -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "nene")
	level.hero.invulnerable = true
	await wait_physics_frames(3)


func _near(x: float) -> Enemy:
	var e := level.spawn_enemy("forest_imp", level.hero.global_position + Vector3(x, 0.1, -1.2))
	e._enter("chase")
	return e


func test_two_never_start_together() -> void:
	var all := [_near(-0.8), _near(0.0), _near(0.8)]
	var started := []
	var was := ["", "", ""]
	for f in 200:
		await wait_physics_frames(1)
		var up := 0
		for i in 3:
			var st: String = all[i].state()
			up += 1 if st == "windup" else 0
			if st == "windup" and was[i] != "windup" and was[i] != "attack":
				started.append(Engine.get_physics_frames())
			was[i] = st
		assert_lt(up, 3)
	assert_gt(started.size(), 2, "they still attack")
	for i in range(1, started.size()):
		assert_gt(started[i] - started[i - 1], 30)


func test_a_guardian_lets_a_blow_finish_but_not_for_ever() -> void:
	var a := _near(-0.8)
	var b := _near(0.8)
	b.mark_elite()
	a._enter("windup")
	assert_false(b._my_turn())
	assert_false(_near(0.0)._my_turn())
	b._state_time = Enemy.GUARDIAN_PATIENCE + 0.1
	assert_true(b._my_turn())
	b._state_time = 0.0
	a._enter("recover")
	assert_true(b._my_turn())


func test_the_others_hold_back_while_a_guardian_strikes() -> void:
	var g := _near(0.8)
	g.mark_elite()
	var a := _near(-0.8)
	assert_true(a._my_turn())
	g._enter("windup")
	g._began = -1000
	assert_false(a._my_turn())
	g._enter("recover")
	assert_true(a._my_turn())
