extends GutTest
## Wallet: gold plus wood / metal scraps / spirit dust.


func test_pay_all_or_nothing() -> void:
	var w := Wallet.new()
	w.add("gold", 100)
	w.add("wood", 3)
	assert_false(w.pay({"gold": 50, "wood": 4}), "one wood short")
	assert_eq(w.gold, 100, "nothing was taken")
	assert_eq(w.amount("wood"), 3)
	assert_true(w.pay({"gold": 100, "wood": 3}), "exactly enough")
	assert_eq(w.gold, 0)
	assert_eq(w.amount("wood"), 0)
	assert_false(w.can_afford({"moon_dust": 1}), "an unknown kind can't be paid")


func test_unknown_material_ignored() -> void:
	var w := Wallet.new()
	w.add("moon_dust", 5)
	assert_false(w.mats.has("moon_dust"))
	assert_eq(w.amount("moon_dust"), 0)
	for m in Wallet.MATERIALS:
		assert_eq(w.amount(m), 0, m)
	var r := Wallet.from_dict({"gold": 7, "mats": {"wood": 2, "echo": 9}})
	assert_eq(r.gold, 7)
	assert_eq(r.amount("wood"), 2)
	assert_false(r.mats.has("echo"))


func test_no_negative() -> void:
	var w := Wallet.new()
	w.add("gold", 5)
	w.add("gold", -20)
	assert_eq(w.gold, 0)
	w.add("spirit_dust", -3)
	assert_eq(w.amount("spirit_dust"), 0)
	var r := Wallet.from_dict({"gold": -40, "mats": {"wood": -1}})
	assert_eq(r.gold, 0)
	assert_eq(r.amount("wood"), 0)


func test_materials_show_once_their_world_is_open() -> void:
	var w := Wallet.new()
	assert_true(w.known("wood", 1))
	assert_false(w.known("sacred_sap", 3))
	assert_true(w.known("sacred_sap", 4))
	w.add("echo_fragments", 1)
	assert_true(w.known("echo_fragments", 1), "found early: shown")
