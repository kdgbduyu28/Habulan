extends GutTest
## ComboBook: step counting, resets, routes that don't repeat, and the pause finisher.

func test_steps_wrap_and_reset() -> void:
	var c := ComboBook.new(TotoyKit.ROUTES)
	assert_eq([c.press(0.0).step, c.press(0.3).step, c.press(0.6).step, c.press(0.9).step], [1, 2, 3, 1])
	assert_eq(c.press(2.0).step, 1, "a long wait starts over")
	c.reset()
	assert_eq(c.press(2.1).step, 1)


func test_no_move_or_route_twice_running() -> void:
	for routes in [TotoyKit.ROUTES, TeksKit.ROUTES]:
		var c := ComboBook.new(routes)
		var last := ""
		var last_chain := []
		var t := 0.0
		for i in 100:
			var chain := []
			for k in 3:
				var hit := c.press(t)
				t += 0.3
				assert_ne(hit.move, last, "move %d of chain %d" % [k, i])
				last = hit.move
				chain.append(hit.move)
			assert_ne(chain, last_chain)
			last_chain = chain


func test_single_pokes_vary_too() -> void:
	var c := ComboBook.new(TotoyKit.ROUTES)
	var last := ""
	for i in 40:
		var hit := c.press(i * 5.0)
		assert_eq(hit.step, 1)
		assert_ne(hit.move, last)
		last = hit.move


func test_pause_finisher() -> void:
	var c := ComboBook.new(TotoyKit.ROUTES, 0.85, 0.5, "slam")
	c.press(0.0)
	c.press(0.6)
	var hit := c.press(1.2)
	assert_eq(hit.move, "slam")
	assert_true(hit.paused)
	c.press(1.5)
	c.press(1.8)
	assert_ne(c.press(2.1).move, "slam", "no pause, no slam")


func test_another_attack_opens_the_chain() -> void:
	var c := ComboBook.new(TotoyKit.ROUTES)
	c.opened_with("dash", 0.0)
	assert_eq(c.press(0.4).step, 2)


func test_every_move_has_a_clip() -> void:
	var names := ["slam", "dash", "riposte", "air", "bash", "counter", "heavy", "heavy_spin"]
	for r in TotoyKit.ROUTES:
		names.append_array(r)
	for m in names:
		assert_true(Figure.CONTACT.has(str(TotoyKit.MOVES[m][0])), m)
	for r in TeksKit.ROUTES:
		for m in r:
			assert_true(Figure.CONTACT.has(str(TeksKit.THROWS[m])), m)
