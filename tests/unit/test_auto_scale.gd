extends GutTest
## AutoScale: sharpness follows the frame rate without swinging back and forth.


func _run(a: AutoScale, fps: float, seconds: float) -> void:
	for i in int(fps * seconds):
		a.feed(1.0 / fps, 60.0)


func test_a_smooth_game_stays_sharp() -> void:
	var a := AutoScale.new()
	_run(a, 60.0, 30.0)
	assert_eq(a.scale(), 1.0)


func test_slow_frames_step_down_and_smooth_ones_climb() -> void:
	var a := AutoScale.new()
	_run(a, 40.0, 1.7)
	assert_eq(a.scale(), 0.85)
	_run(a, 60.0, 25.0)
	assert_eq(a.scale(), 1.0)
	for i in 200:  # the slow stretch may start in the middle of a reading
		if a.feed(1.0 / 40.0, 60.0):
			break
	assert_eq(a.scale(), 0.85, "too much at full")
	_run(a, 60.0, 90.0)
	assert_eq(a.scale(), 0.85, "so it isn't tried again")


func test_no_gain_means_full_sharpness() -> void:
	var a := AutoScale.new()
	_run(a, 30.0, 8.0)
	assert_eq(a.scale(), 1.0, "a 30 FPS screen gains nothing from a blurred picture")
	_run(a, 30.0, 40.0)
	assert_eq(a.scale(), 1.0)


func test_loading_hitches_do_not_count() -> void:
	var a := AutoScale.new()
	for i in 20:
		a.feed(0.6, 60.0)
	assert_eq(a.scale(), 1.0)
