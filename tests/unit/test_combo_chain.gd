extends GutTest
## ComboChain: step counting, wrap after step 3, reset after a pause.


func test_chain_counts_up() -> void:
	var c := ComboChain.new()
	assert_eq(c.press(0.0), 1)
	assert_eq(c.press(0.3), 2)
	assert_eq(c.press(0.6), 3)


func test_chain_wraps_after_three() -> void:
	var c := ComboChain.new()
	c.press(0.0)
	c.press(0.3)
	c.press(0.6)
	assert_eq(c.press(0.9), 1)


func test_chain_resets_after_pause() -> void:
	var c := ComboChain.new()
	assert_eq(c.press(0.0), 1)
	assert_eq(c.press(0.8), 1)


func test_reset_clears_chain() -> void:
	var c := ComboChain.new()
	c.press(0.0)
	c.press(0.2)
	c.reset()
	assert_eq(c.press(0.3), 1)
