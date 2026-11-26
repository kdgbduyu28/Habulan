extends GutTest


func test_short_press_is_light() -> void:
	assert_eq(PressClassifier.classify(0.2), "light")


func test_hold_threshold_is_heavy() -> void:
	assert_eq(PressClassifier.classify(0.35), "heavy")


func test_long_hold_is_heavy() -> void:
	assert_eq(PressClassifier.classify(1.0), "heavy")
