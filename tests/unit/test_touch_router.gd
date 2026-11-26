extends GutTest

var _r: TouchRouter


func before_each() -> void:
	_r = TouchRouter.new({
		"shoot": Rect2(1000, 500, 120, 120),
		"jump": Rect2(800, 560, 112, 112),
		"skill": Rect2(900, 300, 100, 100),
	})


func test_three_fingers_held() -> void:
	assert_eq(_r.press(0, Vector2(1050, 550)), "shoot")
	assert_eq(_r.press(1, Vector2(850, 600)), "jump")
	var h := _r.held()
	assert_eq(h.size(), 2)
	assert_true("shoot" in h)
	assert_true("jump" in h)
	assert_eq(_r.release(1), "jump")
	assert_eq(_r.held(), ["shoot"])


func test_press_outside_any_button() -> void:
	assert_eq(_r.press(0, Vector2(10, 10)), "")
	assert_eq(_r.held(), [])


func test_slide_off_releases_only_that_button() -> void:
	_r.press(0, Vector2(1050, 550))
	_r.press(1, Vector2(850, 600))
	assert_eq(_r.move(0, Vector2(1050, 550)), "", "still on the button")
	assert_eq(_r.move(0, Vector2(300, 100)), "shoot")
	assert_eq(_r.held(), ["jump"])
	assert_eq(_r.release(0), "", "already released")


func test_release_all() -> void:
	_r.press(0, Vector2(1050, 550))
	_r.press(1, Vector2(850, 600))
	var out := _r.release_all()
	assert_eq(out.size(), 2)
	assert_true("shoot" in out)
	assert_true("jump" in out)
	assert_eq(_r.active_fingers(), 0)
	assert_eq(_r.held(), [])


func test_move_after_button_removed() -> void:
	_r.press(0, Vector2(1050, 550))
	_r.set_buttons({"jump": Rect2(800, 560, 112, 112)})
	assert_eq(_r.move(0, Vector2(1050, 550)), "shoot")
	assert_eq(_r.active_fingers(), 0)


func test_active_fingers_counts() -> void:
	assert_eq(_r.active_fingers(), 0)
	_r.press(0, Vector2(1050, 550))
	assert_eq(_r.active_fingers(), 1)
	_r.press(1, Vector2(10, 10))
	assert_eq(_r.active_fingers(), 1, "a miss holds nothing")
	_r.press(2, Vector2(950, 350))
	assert_eq(_r.active_fingers(), 2)
	_r.release(0)
	assert_eq(_r.active_fingers(), 1)


func test_release_action_drops_all_fingers_on_it() -> void:
	_r.press(0, Vector2(1050, 550))
	_r.press(1, Vector2(1060, 560))
	assert_eq(_r.active_fingers(), 2)
	_r.release_action("shoot")
	assert_eq(_r.active_fingers(), 0)
