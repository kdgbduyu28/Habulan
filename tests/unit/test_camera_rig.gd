extends GutTest
## CameraRig: recentering, lock framing, pitch clamp, spring clamp, input mapping.


func test_no_recenter_before_idle_threshold() -> void:
	assert_eq(CameraRig.recenter_yaw(0.0, PI, 1.0, true, 0.1), 0.0)
	assert_eq(CameraRig.recenter_yaw(0.0, PI, 2.0, false, 0.1), 0.0)


func test_recenter_moves_toward_behind_hero_capped() -> void:
	# Hero facing PI means "behind the hero" is yaw PI. 2.0 rad/s * 0.1 s = 0.2.
	assert_almost_eq(CameraRig.recenter_yaw(0.0, PI, 2.0, true, 0.1), 0.2, 0.0001)


func test_recenter_takes_short_arc() -> void:
	assert_almost_eq(CameraRig.recenter_yaw(0.0, -0.1, 2.0, true, 0.1), -0.1, 0.0001)
	assert_almost_eq(CameraRig.recenter_yaw(0.0, 6.0, 2.0, true, 0.1), -0.2, 0.0001)


func test_lock_yaw_faces_target() -> void:
	assert_almost_eq(CameraRig.lock_yaw(Vector3.ZERO, Vector3(0, 0, -5)), 0.0, 0.0001)
	# Target toward -X is positive yaw.
	assert_almost_eq(CameraRig.lock_yaw(Vector3.ZERO, Vector3(-5, 0, 0)), PI / 2.0, 0.0001)


func test_pitch_clamped() -> void:
	assert_eq(CameraRig.clamp_pitch(-2.0), CameraRig.PITCH_MIN)
	assert_eq(CameraRig.clamp_pitch(1.0), CameraRig.PITCH_MAX)
	assert_eq(CameraRig.clamp_pitch(-0.3), -0.3)


func test_spring_length_clamps_to_hit() -> void:
	assert_almost_eq(CameraRig.spring_length(5.5, 2.0), 1.8, 0.0001)
	assert_almost_eq(CameraRig.spring_length(5.5, 0.5), 0.6, 0.0001)
	assert_almost_eq(CameraRig.spring_length(5.5, -1.0), 5.5, 0.0001)


func test_invert_y_flips_pitch() -> void:
	var a := CameraRig.apply_input(0.0, -0.3, Vector2(0, 1), 1.0, false, 0.1)
	var b := CameraRig.apply_input(0.0, -0.3, Vector2(0, 1), 1.0, true, 0.1)
	assert_almost_eq(a.y, -0.6, 0.0001)
	assert_almost_eq(b.y, 0.0, 0.0001)


func test_stick_right_turns_camera_right() -> void:
	var r := CameraRig.apply_input(0.0, -0.3, Vector2(1, 0), 1.0, false, 0.1)
	assert_almost_eq(r.x, -0.3, 0.0001)


func test_wants_recenter_only_when_walking_forward_roughly_along_view() -> void:
	assert_true(CameraRig.wants_recenter(Vector2(0, -1), 0.1, 0.0))
	assert_false(CameraRig.wants_recenter(Vector2(1, 0), 0.0, 0.0), "strafing")
	assert_false(CameraRig.wants_recenter(Vector2(0, 1), 0.0, 0.0), "walking back")
	assert_false(CameraRig.wants_recenter(Vector2(0, -1), PI * 0.5, 0.0), "facing 90 deg off")
