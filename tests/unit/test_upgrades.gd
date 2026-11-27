extends GutTest
## Upgrades: Tao's fixed World 1 stock, exact funds, one-time buys, per-hero effects.


func _rich() -> SaveGame:
	var s := SaveGame.new()
	s.wallet.add("gold", 5000)
	for m in Wallet.MATERIALS:
		s.wallet.add(m, 100)
	return s


func test_stock_world1() -> void:
	var stock := Upgrades.stock(SaveGame.new(), 1)
	assert_eq(stock.size(), 11)
	var ids: Array = stock.map(func(e): return str(e.id))
	assert_eq(ids, ["arnis_grip", "hardwood_stick", "riveted_rim", "strong_band", "better_pouch",
			"trick_pellets", "teks_focus", "charm_pouch", "spell_efficiency", "long_ward",
			"extra_quick_slot"])
	var by_hero := {}
	for e in stock:
		by_hero[str(e.hero)] = int(by_hero.get(str(e.hero), 0)) + 1
	assert_eq(by_hero, {"totoy": 3, "nene": 3, "teks": 4, "shared": 1})
	var cost: Dictionary = Db.upgrade("hardwood_stick").cost
	assert_eq(int(cost.gold), 200)
	assert_eq(int(cost.wood), 6)
	assert_eq(int(cost.metal_scraps), 2)


func test_exact_and_short_funds() -> void:
	var s := SaveGame.new()
	s.wallet.add("gold", 120)
	s.wallet.add("wood", 3)
	assert_false(Upgrades.can_buy(s, "arnis_grip"), "1 wood short: the button is disabled")
	assert_false(Upgrades.buy(s, "arnis_grip"))
	assert_eq(s.wallet.gold, 120, "nothing changes")
	assert_eq(s.wallet.amount("wood"), 3)
	assert_false(Upgrades.owned(s, "arnis_grip"))
	s.wallet.add("wood", 1)
	assert_true(Upgrades.can_buy(s, "arnis_grip"), "exactly enough")
	assert_true(Upgrades.buy(s, "arnis_grip"))
	assert_eq(s.wallet.gold, 0, "exactly enough leaves 0")
	assert_eq(s.wallet.amount("wood"), 0)
	assert_true(Upgrades.owned(s, "arnis_grip"))
	var g := SaveGame.new()
	g.wallet.add("gold", 119)
	g.wallet.add("wood", 4)
	assert_false(Upgrades.buy(g, "arnis_grip"), "1 gold short")
	assert_eq(g.wallet.gold, 119)


func test_cannot_buy_twice() -> void:
	var s := _rich()
	assert_true(Upgrades.buy(s, "strong_band"))
	var gold := s.wallet.gold
	assert_false(Upgrades.can_buy(s, "strong_band"))
	assert_false(Upgrades.buy(s, "strong_band"), "upgrades are one-time")
	assert_eq(s.wallet.gold, gold, "never charged twice")
	assert_false(Upgrades.buy(s, "no_such_upgrade"))


func test_effects_merge_for_hero_only() -> void:
	var s := _rich()
	assert_eq(Upgrades.effects_for(s, "totoy"), {"mul": {}, "add": {}}, "nothing owned yet")
	Upgrades.buy(s, "arnis_grip")
	Upgrades.buy(s, "hardwood_stick")
	Upgrades.buy(s, "strong_band")
	var t := Upgrades.effects_for(s, "totoy")
	assert_almost_eq(float(t.mul.light_damage), 1.2, 0.0001)
	assert_almost_eq(float(t.mul.heavy_damage), 1.25, 0.0001)
	assert_almost_eq(float(t.add.heavy_cost), -4.0, 0.0001)
	assert_false(t.mul.has("pebble_damage"), "Nene's band is not Totoy's")
	var n := Upgrades.effects_for(s, "nene")
	assert_almost_eq(float(n.mul.pebble_damage), 1.25, 0.0001)
	assert_almost_eq(float(n.mul.shot_speed), 1.15, 0.0001)
	assert_false(n.mul.has("light_damage"))
	assert_eq(Upgrades.effects_for(s, "teks"), {"mul": {}, "add": {}})
	Upgrades.buy(s, "charm_pouch")
	assert_almost_eq(float(Upgrades.effects_for(s, "totoy").add.charm_slots), 1.0, 0.0001,
			"the pouch is sold under Teks but reaches every hero")


func test_shared_quick_slot() -> void:
	var s := _rich()
	assert_eq(Upgrades.quick_slots(s), 1)
	assert_true(Upgrades.buy(s, "extra_quick_slot"))
	assert_eq(Upgrades.quick_slots(s), 2)
	for hero in Db.HERO_IDS:
		assert_almost_eq(float(Upgrades.effects_for(s, hero).add.quick_slots), 1.0, 0.0001, hero)


func test_has_dot() -> void:
	var s := SaveGame.new()
	assert_false(Upgrades.has_dot(s), "nothing affordable with an empty wallet")
	s.wallet.add("gold", 120)
	s.wallet.add("wood", 4)
	assert_true(Upgrades.has_dot(s))
	Upgrades.buy(s, "arnis_grip")
	assert_false(Upgrades.has_dot(s), "spent out: no dot")
