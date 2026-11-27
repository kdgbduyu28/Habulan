extends GutTest
## Charms (owned + equipped per hero, slot limit) and consumables (carry cap, use, quick slots).


func _rich() -> SaveGame:
	var s := SaveGame.new()
	s.wallet.add("gold", 5000)
	for m in Wallet.MATERIALS:
		s.wallet.add(m, 100)
	return s


func test_equip_needs_owned() -> void:
	var s := _rich()
	assert_false(Charms.equip(s, "totoy", "iron_charm"), "not owned yet")
	assert_eq(Charms.equipped(s, "totoy"), [])
	assert_true(Charms.buy(s, "iron_charm"))
	assert_false(Charms.buy(s, "iron_charm"), "a charm is bought once")
	assert_true(Charms.equip(s, "totoy", "iron_charm"))
	assert_eq(Charms.equipped(s, "totoy"), ["iron_charm"])
	assert_eq(Charms.equipped(s, "nene"), [], "equipped per hero")
	Charms.unequip(s, "totoy", "iron_charm")
	assert_eq(Charms.equipped(s, "totoy"), [])
	assert_false(Charms.equip(s, "totoy", "no_such_charm"))


func test_slot_limit_replaces_oldest() -> void:
	var s := _rich()
	for id in ["heart_charm", "iron_charm", "wind_charm"]:
		Charms.buy(s, id)
	assert_eq(Charms.slots(s), 1)
	Charms.equip(s, "nene", "heart_charm")
	Charms.equip(s, "nene", "iron_charm")
	assert_eq(Charms.equipped(s, "nene"), ["iron_charm"], "full: the oldest came off")


func test_pouch_adds_slot() -> void:
	var s := _rich()
	for id in ["heart_charm", "iron_charm", "wind_charm"]:
		Charms.buy(s, id)
	assert_true(Upgrades.buy(s, "charm_pouch"))
	assert_eq(Charms.slots(s), 2)
	Charms.equip(s, "teks", "heart_charm")
	Charms.equip(s, "teks", "iron_charm")
	assert_eq(Charms.equipped(s, "teks"), ["heart_charm", "iron_charm"])
	Charms.equip(s, "teks", "wind_charm")
	assert_eq(Charms.equipped(s, "teks"), ["iron_charm", "wind_charm"])
	var fx := Charms.effects_for(s, "teks")
	assert_almost_eq(float(fx.mul.damage_taken), 0.85, 0.0001)
	assert_almost_eq(float(fx.add.dodge_cost), -5.0, 0.0001)


func test_consumable_cap_5() -> void:
	var s := _rich()
	assert_true(Consumables.buy(s, "rice_cake", 3))
	assert_eq(s.wallet.gold, 5000 - 60)
	assert_true(Consumables.buy(s, "rice_cake", 2))
	assert_eq(Consumables.count(s, "rice_cake"), 5)
	var gold := s.wallet.gold
	assert_false(Consumables.buy(s, "rice_cake"), "the carry limit is 5")
	assert_eq(s.wallet.gold, gold, "no charge past the cap")
	assert_false(Consumables.buy(s, "kakanin", 6), "6 at once is past the cap too")
	assert_false(Consumables.buy(s, "lantern_oil"), "hidden until the Spirit Lantern")
	var ids: Array = Consumables.stock().map(func(d): return str(d.id))
	assert_eq(ids, ["rice_cake", "kakanin", "ward_salt"])
	var poor := SaveGame.new()
	poor.wallet.add("gold", 39)
	assert_false(Consumables.buy(poor, "ward_salt"), "1 gold short")
	poor.wallet.add("gold", 1)
	assert_true(Consumables.buy(poor, "ward_salt"))
	assert_eq(poor.wallet.gold, 0)


func test_use_decrements() -> void:
	var s := _rich()
	Consumables.buy(s, "kakanin", 2)
	assert_true(Consumables.use(s, "kakanin"))
	assert_eq(Consumables.count(s, "kakanin"), 1)
	assert_true(Consumables.use(s, "kakanin"))
	assert_eq(Consumables.count(s, "kakanin"), 0)
	assert_false(Consumables.use(s, "kakanin"), "none left")
	assert_false(s.consumables.has("kakanin"))


func test_assign_quick() -> void:
	var s := _rich()
	assert_true(Consumables.assign_quick(s, "nene", 0, "rice_cake"))
	assert_eq(s.quick.nene, ["rice_cake"])
	assert_false(Consumables.assign_quick(s, "nene", 1, "kakanin"), "only 1 quick slot yet")
	Upgrades.buy(s, "extra_quick_slot")
	assert_true(Consumables.assign_quick(s, "nene", 1, "kakanin"))
	assert_eq(s.quick.nene, ["rice_cake", "kakanin"])
	assert_true(Consumables.assign_quick(s, "nene", 1, "rice_cake"), "moving an item")
	assert_eq(s.quick.nene, ["", "rice_cake"])
