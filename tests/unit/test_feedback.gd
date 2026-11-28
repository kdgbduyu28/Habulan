extends GutTest
## Feedback (Polish Task 2): hit-stop, camera shake, sparks and the hurt flash. Engine.time_scale
## is always put back, even when a test fails half-way.

var fb: Feedback = null
var _shake_was: Variant = null


func before_each() -> void:
	fb = Feedback.new()
	fb.allow_under_test = true
	add_child_autofree(fb)
	_shake_was = Game.save.settings.get("shake", null)


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if _shake_was == null:
		Game.save.settings.erase("shake")
	else:
		Game.save.settings["shake"] = _shake_was


## Waits (in real time, at most 2 s) until the running hit-stop has ended.
func _wait_stop_end() -> void:
	var t0 := Time.get_ticks_msec()
	while fb.is_stopping() and Time.get_ticks_msec() - t0 < 2000:
		await wait_frames(1)


func test_hit_stop_restores_time_scale() -> void:
	assert_true(fb.hit_stop(Feedback.MELEE_STOP))
	assert_true(fb.is_stopping())
	assert_almost_eq(Engine.time_scale, Feedback.STOP_SCALE, 0.0001, "slowed to 0.05")
	var t0 := Time.get_ticks_msec()
	await _wait_stop_end()
	assert_false(fb.is_stopping())
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001, "restored")
	assert_lt(Time.get_ticks_msec() - t0, 1000, "about 0.05 s of real time, not scaled time")


func test_hit_stop_never_stacks() -> void:
	assert_true(fb.hit_stop(Feedback.TIMED_STOP))
	assert_false(fb.hit_stop(Feedback.MELEE_STOP), "a second one while the first runs is skipped")
	assert_almost_eq(Engine.time_scale, Feedback.STOP_SCALE, 0.0001, "not 0.05 x 0.05")
	await _wait_stop_end()
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001)
	get_tree().paused = true
	assert_false(fb.hit_stop(Feedback.MELEE_STOP), "skipped while the tree is paused")
	get_tree().paused = false
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001)
	fb.allow_under_test = false
	assert_false(fb.hit_stop(Feedback.MELEE_STOP), "off under GUT unless a test asks for it")
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001)


func test_hit_stop_restored_when_freed() -> void:
	assert_true(fb.hit_stop(1.0))
	remove_child(fb)
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001, "leaving the tree ends the stop")
	add_child(fb)


func test_shake_respects_setting() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	fb.camera = cam
	Game.save.settings["shake"] = false
	fb.shake(Feedback.HURT_SHAKE)
	assert_eq(fb.shake_amplitude(), 0.0, "no shake with the setting off")
	await wait_frames(2)
	assert_eq(cam.h_offset, 0.0)
	assert_eq(cam.v_offset, 0.0)
	Game.save.settings["shake"] = true
	fb.shake(Feedback.HURT_SHAKE)
	assert_almost_eq(fb.shake_amplitude(), Feedback.HURT_SHAKE, 0.001)
	fb.shake(Feedback.HEAVY_SHAKE)
	assert_almost_eq(fb.shake_amplitude(), Feedback.HURT_SHAKE, 0.001, "a smaller shake doesn't cut a bigger one")
	await wait_frames(2)
	assert_gt(Vector2(cam.h_offset, cam.v_offset).length(), 0.0, "the camera offset moves")
	assert_lte(Vector2(cam.h_offset, cam.v_offset).length(), Feedback.HURT_SHAKE + 0.0001)
	await wait_seconds(Feedback.SHAKE_TIME + 0.15)
	assert_eq(fb.shake_amplitude(), 0.0, "decayed")
	assert_eq(cam.h_offset, 0.0, "back to rest")
	assert_eq(cam.v_offset, 0.0)


func test_sparks_free_themselves() -> void:
	var p := fb.sparks(Vector3(1, 2, 3), Feedback.GOLD)
	assert_true(p is CPUParticles3D, "Compatibility-safe CPU particles")
	assert_eq(p.amount, Feedback.SPARK_COUNT)
	assert_true(p.one_shot)
	assert_almost_eq(p.lifetime, Feedback.SPARK_TIME, 0.0001)
	assert_eq(p.color, Feedback.GOLD)
	assert_almost_eq(p.global_position.distance_to(Vector3(1, 2, 3)), 0.0, 0.001)
	await wait_seconds(Feedback.SPARK_TIME + 0.4)
	assert_false(is_instance_valid(p), "freed after the burst")


func test_spark_colours() -> void:
	var i := HitInfo.new()
	i.team = "hero"
	i.source = "melee"
	assert_eq(Feedback.spark_colour(i), Feedback.WHITE)
	i.source = "lid"
	assert_eq(Feedback.spark_colour(i), Feedback.GOLD)
	i.source = "spell"
	i.element = "gust"
	assert_eq(Feedback.spark_colour(i), Feedback.PURPLE)
	i.element = "spark"
	assert_eq(Feedback.spark_colour(i), Feedback.ORANGE)


func test_hurt_flash_fades() -> void:
	fb.hurt_flash()
	assert_gt(fb.hurt_flash_strength(), 0.5, "the red edge shows")
	await wait_seconds(Feedback.HURT_TIME + 0.2)
	assert_eq(fb.hurt_flash_strength(), 0.0, "and fades")
