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


func test_stick_actions() -> void:
	assert_eq(TouchRouter.stick_actions(Vector2(-0.8, -0.7)), ["move_left", "aim_up"])
	assert_eq(TouchRouter.stick_actions(Vector2(0.2, 0.1)), [])
	assert_eq(TouchRouter.stick_actions(Vector2(0.9, 0.8)), ["move_right", "crouch"])
