extends GutTest
## HeroMotion: camera-relative input, speed bands, ledge limits, yaw turning.


func _assert_v3(a: Vector3, b: Vector3) -> void:
	assert_true(a.is_equal_approx(b), "%s != %s" % [str(a), str(b)])


func test_forward_input_with_zero_yaw_goes_minus_z() -> void:
	_assert_v3(HeroMotion.camera_relative(Vector2(0, -1), 0.0), Vector3(0, 0, -1))


func test_yaw_rotates_input() -> void:
	_assert_v3(HeroMotion.camera_relative(Vector2(0, -1), PI / 2.0), Vector3(-1, 0, 0))


func test_input_length_clamped() -> void:
	assert_almost_eq(HeroMotion.camera_relative(Vector2(1, -1), 0.0).length(), 1.0, 0.001)


func test_partial_input_keeps_length() -> void:
	assert_almost_eq(HeroMotion.camera_relative(Vector2(0, -0.4), 1.0).length(), 0.4, 0.001)


func test_speed_bands() -> void:
	assert_eq(HeroMotion.speed_for(0.1, 2.5, 5.5), 0.0)
	assert_eq(HeroMotion.speed_for(0.5, 2.5, 5.5), 2.5)
	assert_eq(HeroMotion.speed_for(0.9, 2.5, 5.5), 5.5)


func test_ledge_limits() -> void:
	assert_false(HeroMotion.ledge_climbable(0.0, 0.3))
	assert_true(HeroMotion.ledge_climbable(0.0, 1.0))
	assert_true(HeroMotion.ledge_climbable(0.0, 1.3))
	assert_false(HeroMotion.ledge_climbable(0.0, 1.4))


func test_turn_toward_shortest_way() -> void:
	assert_almost_eq(HeroMotion.turn_toward(3.0, -3.0, 0.1), 3.1, 0.0001)


func test_turn_toward_never_overshoots() -> void:
	assert_eq(HeroMotion.turn_toward(0.0, 0.2, 1.0), 0.2)
	assert_eq(HeroMotion.turn_toward(3.0, -3.0, 1.0), -3.0)
