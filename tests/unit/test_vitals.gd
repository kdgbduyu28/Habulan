extends GutTest
## Vitals: hearts in quarters, per-hero damage multipliers, stamina spend and regen.


func test_totoy_mult() -> void:
	var v := Vitals.new()
	v.taken_mult = 0.75
	assert_eq(v.damage(4), 3)
	assert_eq(v.quarters, 9)


func test_nene_mult() -> void:
	var v := Vitals.new()
	v.taken_mult = 1.25
	assert_eq(v.damage(2), 3)


func test_minimum_one_quarter() -> void:
	var v := Vitals.new()
	v.taken_mult = 0.75
	assert_eq(v.damage(1), 1)
	assert_eq(v.quarters, 11)


func test_death_at_zero_and_clamped() -> void:
	var v := Vitals.new()
	assert_eq(v.damage(99), 12)
	assert_eq(v.quarters, 0)
	assert_true(v.is_dead())
	assert_eq(v.damage(3), 0)
	assert_eq(v.quarters, 0)


func test_lose_ignores_mult() -> void:
	var v := Vitals.new()
	v.taken_mult = 0.75
	v.lose(4)
	assert_eq(v.quarters, 8)


func test_lose_clamps_at_zero() -> void:
	var v := Vitals.new()
	v.lose(50)
	assert_eq(v.quarters, 0)
	assert_true(v.is_dead())


func test_heal_caps_at_max() -> void:
	var v := Vitals.new()
	v.quarters = 10
	v.heal(5)
	assert_eq(v.quarters, 12)


func test_refill_restores_hearts_and_stamina() -> void:
	var v := Vitals.new()
	v.damage(12)
	v.spend(60.0)
	v.refill()
	assert_eq(v.quarters, 12)
	assert_false(v.is_dead())
	assert_almost_eq(v.stamina, 100.0, 0.001)


func test_spend_refuses_when_short() -> void:
	var v := Vitals.new()
	v.stamina = 20.0
	assert_false(v.can_spend(25.0))
	assert_false(v.spend(25.0))
	assert_almost_eq(v.stamina, 20.0, 0.001)


func test_spend_takes_cost_when_affordable() -> void:
	var v := Vitals.new()
	assert_true(v.spend(25.0))
	assert_almost_eq(v.stamina, 75.0, 0.001)


func test_regen_waits_for_delay() -> void:
	var v := Vitals.new()
	v.spend(50.0)
	v.tick(0.5)
	assert_almost_eq(v.stamina, 50.0, 0.001)
	v.tick(0.5)
	assert_almost_eq(v.stamina, 58.0, 0.001)


func test_fresh_vitals_regen_immediately() -> void:
	var v := Vitals.new()
	v.stamina = 0.0
	v.tick(0.5)
	assert_almost_eq(v.stamina, 20.0, 0.001)


func test_regen_caps_at_max() -> void:
	var v := Vitals.new()
	v.spend(10.0)
	v.tick(10.0)
	assert_almost_eq(v.stamina, 100.0, 0.001)


func test_spend_resets_regen_timer() -> void:
	var v := Vitals.new()
	v.spend(50.0)
	v.tick(0.8)
	v.spend(0.0)
	v.tick(0.5)
	assert_almost_eq(v.stamina, 50.0, 0.001)


func test_damage_zero_or_negative_deals_nothing() -> void:
	var v := Vitals.new()
	assert_eq(v.damage(0), 0)
	assert_eq(v.damage(-3), 0)
	assert_eq(v.quarters, 12)


func test_negative_lose_and_heal_are_ignored() -> void:
	var v := Vitals.new()
	v.quarters = 6
	v.lose(-4)
	assert_eq(v.quarters, 6)
	v.heal(-4)
	assert_eq(v.quarters, 6)


func test_negative_spend_refused() -> void:
	var v := Vitals.new()
	v.stamina = 50.0
	assert_false(v.spend(-10.0))
	assert_almost_eq(v.stamina, 50.0, 0.001)


func test_small_protections_add_up() -> void:
	var v := Vitals.new()
	v.max_quarters = 400
	v.quarters = 400
	v.taken_mult = 1.25
	assert_eq(v.damage(5), 6, "6.25: not a whole quarter more")
	for i in 7:
		v.damage(5)
	assert_eq(400 - v.quarters, 50, "8 hits of 6.25")
	v.taken_mult = 0.92
	v.quarters = 400
	for i in 25:
		v.damage(3)
	assert_almost_eq(400 - v.quarters, 69, 1)
