extends GutTest
## Focus: Boy Teks's spell meter (max 100, 2/s regen, all-or-nothing spends).


func test_starts_full() -> void:
	assert_eq(Focus.new().value, 100.0)


func test_spend_all_or_nothing() -> void:
	var f := Focus.new()
	assert_true(f.spend(15.0))
	assert_eq(f.value, 85.0)
	assert_false(f.spend(90.0))
	assert_eq(f.value, 85.0)


func test_cannot_cast_without_focus() -> void:
	var f := Focus.new()
	f.value = 10.0
	assert_false(f.can_spend(15.0))
	assert_false(f.spend(15.0))
	assert_eq(f.value, 10.0)
	assert_gte(f.value, 0.0)


func test_regen_caps_at_max() -> void:
	var f := Focus.new()
	f.value = 99.0
	f.tick(5.0)
	assert_eq(f.value, 100.0)


func test_refill() -> void:
	var f := Focus.new()
	f.spend(60.0)
	f.refill()
	assert_eq(f.value, Focus.MAX)


func test_vitals_refill_refills_focus() -> void:
	var v := Vitals.new()
	v.focus = Focus.new()
	v.focus.spend(50.0)
	v.refill()
	assert_eq(v.focus.value, Focus.MAX)
