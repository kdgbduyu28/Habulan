extends GutTest


func test_forward_left_never_goes_back() -> void:
	assert_eq(CameraMath.forward_left(500, 400, 1280), 500.0)


func test_forward_left_follows_hero() -> void:
	assert_eq(CameraMath.forward_left(0, 1000, 1280), 488.0)


func test_arena_centred_on_wide_phone() -> void:
	assert_eq(CameraMath.arena_bounds(3000, 4100, 1600), Vector2(2750, 4350))


func test_arena_wide_enough_is_used_as_is() -> void:
	assert_eq(CameraMath.arena_bounds(3000, 4400, 1280), Vector2(3000, 4400))


func test_spawn_just_off_the_visible_edge() -> void:
	assert_eq(CameraMath.spawn_x("right", 2750, 1600), 4390.0)
	assert_eq(CameraMath.spawn_x("left", 2750, 1600), 2710.0)
