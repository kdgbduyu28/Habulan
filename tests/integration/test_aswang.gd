extends GutTest
## The Aswang (Plan 4 Task 5) on the test-boss fixture with a fresh Game.save: the tells for
## the real body among its shadow doubles, the timed block, and one-time rewards.

var level: Level
var _real_save: SaveGame


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _load(hero_id := "totoy") -> void:
	if level != null and is_instance_valid(level):
		for region in level.find_children("*", "NavigationRegion3D", true, false):
			(region as NavigationRegion3D).enabled = false
		level.queue_free()
		await wait_physics_frames(1)
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-boss", hero_id)
	await wait_physics_frames(2)


func _boss() -> Aswang:
	return level.get_node_or_null("Enemies/aswang") as Aswang


func _hit(source: String, element := "", damage := 0) -> HitInfo:
	var i := HitInfo.new()
	i.team = "hero"
	i.source = source
	i.element = element
	i.damage = damage
	return i


func test_fixture_validates() -> void:
	var errors := LayoutValidator.validate(LevelLayout.parse(Db.level("test-boss")))
	assert_eq(errors.size(), 0, "validator errors: %s" % ", ".join(errors))


func test_only_real_casts_shadow() -> void:
	await _load()
	var a := _boss()
	assert_not_null(a, "spawned from its enemy marker")
	assert_eq(a.max_hp, 600)
	a.spawn_doubles(2)
	await wait_physics_frames(2)
	var ds := a.living_doubles()
	assert_eq(ds.size(), 2)
	assert_true(a.has_blob_shadow(), "the real body has a floor shadow")
	var sh := a.get_node("BlobShadow") as MeshInstance3D
	assert_almost_eq(sh.global_position.y, a.home.y + 0.03, 0.05, "on the floor, not under the wings")
	assert_true(a.is_in_group("lockable"), "only the real one can be locked")
	var real_casts := false
	for mi in a.get_node("Figure").find_children("*", "GeometryInstance3D", true, false):
		if (mi as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			real_casts = true
	assert_true(real_casts, "and it casts real shadows")
	for d in ds:
		assert_null(d.get_node_or_null("BlobShadow"), "a double has no floor shadow")
		assert_false(d.is_in_group("lockable"), "a double is never lockable")
		for mi in d.find_children("*", "GeometryInstance3D", true, false):
			assert_eq((mi as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
					"a double casts no shadow")


func test_spark_marks_real() -> void:
	await _load("nene")
	var a := _boss()
	a.spawn_doubles(2)
	await wait_physics_frames(1)
	var d := a.living_doubles()[0]
	var hp := a.hp
	d.take_hit(_hit("shot", "spark", 6))
	assert_false(d.is_alive(), "a spark on a double only dispels it")
	assert_false(a.is_spark_lit(), "and marks nothing")
	assert_eq(a.hp, hp, "the real one is untouched")
	a.take_hit(_hit("shot", "spark", 6))
	assert_true(a.is_spark_lit(), "a spark on the real one lights it")
	assert_almost_eq(a.spark_time(), Aswang.SPARK_TIME, 0.05, "for 3 s")
	assert_eq(a.hp, hp - 6, "and still hurts it")
	await wait_physics_frames(2)
	var glow := false
	for m in a._meshes:
		var mat := (m as MeshInstance3D).material_override as ShaderMaterial
		if mat != null and (mat.get_shader_parameter("emission") as Color).b > 0.1:
			glow = true
	assert_true(glow, "an emissive outline shows")
	a.take_hit(_hit("shot", "pebble", 6))
	assert_almost_eq(a.spark_time(), Aswang.SPARK_TIME, 0.2, "a pebble doesn't refresh or clear it")


func test_reveal_marks_real() -> void:
	await _load("teks")
	var a := _boss()
	a.spawn_doubles(2)
	await wait_physics_frames(1)
	var ds := a.living_doubles()
	# Stand 4 m from the real one, within the reveal's 8 m of everything.
	level.hero.global_position = a.home + Vector3(-4.0, 0.05, 0.0)
	for d in ds:
		d.global_position = a.home + Vector3(-4.0, 1.0, 3.0)
	assert_false(a.is_marked())
	assert_true((level.hero.kit as TeksKit).cast_spell("reveal"))
	assert_true(a.is_marked(), "Teks's reveal marks the real one")
	assert_almost_eq(a.mark_time(), Aswang.MARK_TIME, 0.05, "for 6 s")
	await wait_physics_frames(1)
	assert_true((a.get_node("RealMark") as Label3D).visible, "with a '!' over it")
	for d in ds:
		assert_true(d.is_alive(), "the reveal doesn't touch a double")
		assert_false(d.has_method("is_marked") and bool(d.call("is_marked")))
		assert_false(d.is_in_group("lockable"), "nor make it lockable")


func test_double_dies_in_one_hit() -> void:
	await _load()
	var a := _boss()
	a.spawn_doubles(3)
	await wait_physics_frames(1)
	var ds := a.living_doubles()
	assert_eq(ds.size(), 3)
	assert_eq(ds[0].hp, 1)
	ds[0].take_hit(_hit("melee", "", 1))
	assert_false(ds[0].is_alive(), "one hit dispels it")
	assert_eq(a.living_doubles().size(), 2)
	await wait_seconds(Enemy.DEATH_TIME + 0.2)
	assert_false(is_instance_valid(ds[0]), "gone after the puff")
	assert_eq(int(level.result.kills.get("aswang", 0)), 0, "a double is not a kill")
	a.hp = 300  # phase 2 (it idles: the hero is far away, so no phase entry plays)
	await wait_physics_frames(1)
	assert_eq(a.phase, 2)
	ds[1].take_hit(_hit("melee", "", 1))
	ds[2].take_hit(_hit("melee", "", 1))
	await wait_seconds(Enemy.DEATH_TIME + 0.2)
	assert_eq(a.living_doubles().size(), 0)
	assert_gt(a._respawn_t, 0.0, "they come back 10 s after all are dispelled in P2/P3")
	a._respawn_t = 0.01
	await wait_physics_frames(3)
	assert_eq(a.living_doubles().size(), 2, "the phase's count again")


func test_lid_timed_block_staggers_dive() -> void:
	await _load("totoy")
	var a := _boss()
	var hero := level.hero
	var ahead := Vector3(-sin(hero.facing), 0.0, -cos(hero.facing))
	a.global_position = hero.global_position + ahead * 2.0 + Vector3.UP * 1.0
	a.dive_target = hero.global_position
	a.force_state("dive")
	assert_eq(a.state(), "dive")
	(hero.kit as TotoyKit).guard(true)
	var full := hero.vitals.quarters
	hero.take_hit(a.dive_hit())
	assert_eq(hero.vitals.quarters, full, "the guard takes the dive")
	assert_eq(a.state(), "stagger", "a timed block staggers it")
	await wait_seconds(AswangBrain.STAGGER_TIME + 0.1)
	assert_eq(a.state(), "recover", "then it lands for the window")
	# A late (plain) block holds, but only a timed block staggers.
	a.force_state("dive")
	hero.take_hit(a.dive_hit())
	assert_eq(hero.vitals.quarters, full, "a plain block still holds")
	assert_eq(a.state(), "dive", "and the dive goes on")


func test_rewards_once() -> void:
	await _load("totoy")
	var objects := level.world.get_node("Objects")
	var heart := objects.get_node("boss_heart") as Pickup
	var gift := objects.get_node("lantern_gift") as Pickup
	var exit := objects.get_node("exit") as LevelExit
	assert_true(level.boss_rewards_held())
	assert_false(heart.visible, "held back until the boss dies")
	assert_eq(heart.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_eq(exit.process_mode, Node.PROCESS_MODE_DISABLED, "the exit too")
	_boss().die()
	await wait_seconds(Enemy.DEATH_TIME + 0.2)
	assert_false(level.boss_rewards_held(), "released on death")
	assert_true(heart.visible)
	assert_eq(int(level.result.kills.get("aswang", 0)), 1)
	for c in objects.get_children():
		assert_false(str(c.name).begins_with("drop_"), "the boss drops nothing")
	heart.collect()
	gift.collect()
	assert_true(Game.save.upgrades.has("spirit_lantern"), "the Spirit Lantern is owned at once")
	assert_true(level.has_lantern())
	assert_not_null(level.dialogue_box, "after_boss plays after the pickup")
	level.dialogue_box.skip()
	assert_eq(level.result.containers, 1)
	exit.reached.emit(level.hero)
	assert_true(level.cleared)
	assert_eq(Game.save.profile.max_quarters, Profile.START_QUARTERS + Profile.CONTAINER_QUARTERS, "one heart container")
	assert_true(Game.save.opened.has("test-boss/boss_heart"))
	assert_true(Game.save.opened.has("test-boss/lantern_gift"))
	# The replay: the fight again, but no second heart or lantern.
	await _load("totoy")
	objects = level.world.get_node("Objects")
	assert_null(objects.get_node_or_null("boss_heart"), "the heart is one-time")
	assert_null(objects.get_node_or_null("lantern_gift"), "the lantern is one-time")
	assert_not_null(_boss(), "the boss can be fought again")
	_boss().die()
	await wait_seconds(Enemy.DEATH_TIME + 0.2)
	exit = objects.get_node("exit") as LevelExit
	assert_eq(exit.process_mode, Node.PROCESS_MODE_INHERIT, "the exit still opens")
	exit.reached.emit(level.hero)
	assert_eq(Game.save.profile.max_quarters, Profile.START_QUARTERS + Profile.CONTAINER_QUARTERS, "still one")


func test_stagger_during_douse_still_summons() -> void:
	await _load()
	var a := _boss()
	a.hp = 300  # phase 2; the hero is far away, so it idles until forced
	a.force_state("douse")
	assert_eq(a.handled_phase, 1, "not handled until the doubles are summoned")
	var big := _hit("melee", "", 1)
	big.stagger = 500
	a.take_hit(big)
	assert_eq(a.state(), "douse", "poise-immune while dousing")
	a.dive_target = a.global_position
	a.on_timed_block()
	assert_eq(a.state(), "douse", "a timed block can't interrupt it either")
	await wait_seconds(AswangBrain.DOUSE_TIME + 0.2)
	assert_eq(a.state(), "summon_doubles")
	a.take_hit(big)
	assert_eq(a.state(), "summon_doubles", "poise-immune while summoning")
	assert_eq(a.living_doubles().size(), 2, "the P2 doubles come")
	assert_eq(a.handled_phase, 2)


func test_nene_survives_three_dives() -> void:
	await _load("nene")
	var a := _boss()
	var hero := level.hero
	assert_eq(hero.vitals.quarters, Profile.START_QUARTERS, "full: 3 hearts")
	assert_eq(a.dive_hit().damage_q, 2, "the real body's dive")
	for i in 3:
		hero._invuln_t = 0.0
		hero.take_hit(a.dive_hit())
	assert_false(hero.vitals.is_dead(), "three dives from full leave Nene standing")
	assert_eq(hero.vitals.quarters, Profile.START_QUARTERS - 8, "2.5 quarters a dive (2 x 1.25): 3, 2, 3")
	for i in 2:
		hero._invuln_t = 0.0
		hero.take_hit(a.dive_hit())
	assert_true(hero.vitals.is_dead(), "the fifth one kills")
