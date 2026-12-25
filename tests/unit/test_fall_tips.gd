extends GutTest
## The line on the dark screen: every boss and every way to be hurt has one, short enough to read.


func _by(kind: String, state := "", source := "melee") -> HitInfo:
	var e := Enemy.new()
	autofree(e)
	e.kind = kind
	e._state = state
	var i := HitInfo.new()
	i.attacker = e
	i.source = source
	return i


func test_the_most_exact_tip_wins() -> void:
	var t := FallTips.table()
	assert_eq(FallTips.tip(_by("hari", "dash"), "nene"), t["hari:dash"])
	assert_eq(FallTips.tip(_by("hari", "cleave", "burst"), "nene"), t["hari:cleave"])
	assert_eq(FallTips.tip(_by("kapre", "recover", "ring"), "nene"), t["ring"])
	assert_eq(FallTips.tip(_by("kapre", "recover"), "nene"), t["kapre"])
	assert_eq(FallTips.tip(_by("shadow_bat"), "nene"), t["flier"])
	assert_eq(FallTips.tip(_by("forest_imp"), "nene"), t["enemy"])
	assert_eq(FallTips.tip(_by("forest_imp"), "totoy"), t["enemy@totoy"])
	assert_eq(FallTips.tip(null, "nene", "fall"), t["fall"])
	assert_eq(FallTips.tip(null, "nene"), "")


func test_every_boss_has_one_and_they_are_short() -> void:
	var t := FallTips.table()
	for boss in ["aswang", "duwende_king", "tikbalang", "kapre", "multo", "hari"]:
		assert_true(t.has(boss), boss)
	for k: String in t:
		assert_lt(str(t[k]).length(), 111, k)


func test_an_ordinary_enemys_blow_names_it() -> void:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "totoy")
	await wait_physics_frames(3)
	var e := level.spawn_enemy("forest_imp", level.hero.global_position + Vector3(0, 0.1, -1.0))
	await wait_physics_frames(2)
	e._face_target()
	e._enter("attack")
	for i in 20:
		await wait_physics_frames(1)
		if level.hero.hurt_by != null:
			break
	assert_not_null(level.hero.hurt_by)
	assert_eq(level.hero.hurt_by.attacker, e)
