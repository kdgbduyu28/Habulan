extends GutTest

func test_extra_life_every_100() -> void:
	var r := RunState.new("1-1", "nene")
	assert_eq(r.add_coins(99), 0); assert_eq(r.lives, 3)
	assert_eq(r.add_coins(1), 1); assert_eq(r.lives, 4)
	assert_eq(r.add_coins(250), 2); assert_eq(r.lives, 6)

func test_lives_cap() -> void:
	var r := RunState.new(); r.lives = 9
	assert_eq(r.add_coins(100), 0); assert_eq(r.lives, 9)

func test_game_over_after_three() -> void:
	var r := RunState.new()
	assert_false(r.lose_life()); assert_false(r.lose_life()); assert_true(r.lose_life())
	assert_true(r.is_game_over()); assert_eq(r.deaths, 3)

func test_continue_costs_rise_and_use_run_coins_first() -> void:
	var r := RunState.new(); r.add_coins(30)
	for i in 3: r.lose_life()
	assert_eq(r.continue_cost(), 50)
	assert_false(r.can_continue(10)); assert_true(r.can_continue(20))
	assert_eq(r.pay_continue(100), 20)
	assert_eq(r.coins, 0); assert_eq(r.lives, 3); assert_eq(r.continues, 1)
	assert_eq(r.continue_cost(), 100)
	assert_eq(r.coins_collected, 30)

func test_spent_coins_do_not_reearn_lives() -> void:
	var r := RunState.new(); r.add_coins(90)
	for i in 3: r.lose_life()
	r.pay_continue(0)
	assert_eq(r.add_coins(10), 1)  # 100 collected total, despite 40 spent

func test_checkpoints_only_move_forward() -> void:
	var r := RunState.new()
	assert_true(r.reach_checkpoint(500)); assert_false(r.reach_checkpoint(400)); assert_true(r.reach_checkpoint(800))
	assert_eq(r.checkpoint_x, 800.0)

func test_secret_once() -> void:
	var r := RunState.new()
	assert_true(r.find_secret("1-3-a")); assert_false(r.find_secret("1-3-a"))
