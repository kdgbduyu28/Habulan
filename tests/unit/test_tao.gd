extends GutTest

var rng: RandomNumberGenerator
var save: SaveGame


func before_each() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 11
	save = SaveGame.new()


func test_buy_with_coins() -> void:
	save.coins = 120
	var item := Tao.buy(save, "w1_goma_tsinelas_common", rng)
	assert_not_null(item)
	assert_eq(save.coins, 0)
	assert_eq(save.stash.size(), 1)
	assert_eq(item.rarity, 0)
	assert_eq(item.base_id, "goma_tsinelas")


func test_cannot_afford() -> void:
	save.coins = 119
	assert_false(Tao.can_buy(save, "w1_goma_tsinelas_common"))
	assert_null(Tao.buy(save, "w1_goma_tsinelas_common", rng))
	assert_eq(save.coins, 119)
	assert_eq(save.stash.size(), 0)


func test_crystal_currency() -> void:
	save.coins = 50
	save.crystals = 15
	var item := Tao.buy(save, "w1_bayabas_tirador_epic", rng)
	assert_not_null(item)
	assert_eq(item.rarity, 2)
	assert_eq(save.crystals, 0)
	assert_eq(save.coins, 50)
	# Coins alone can't buy an epic.
	save.coins = 9999
	assert_false(Tao.can_buy(save, "w1_bayabas_tirador_epic"))


func test_full_stash_refuses_and_keeps_money() -> void:
	save.coins = 120
	for n in Stash.CAPACITY:
		var filler := Item.new()
		filler.uid = "f%d" % n
		filler.base_id = "kamiseta"
		save.stash.add(filler)
	assert_false(Tao.can_buy(save, "w1_goma_tsinelas_common"))
	assert_null(Tao.buy(save, "w1_goma_tsinelas_common", rng))
	assert_eq(save.coins, 120)
	assert_eq(save.stash.size(), Stash.CAPACITY)


func test_stock_hides_locked_worlds() -> void:
	var entries: Array = Db.shop_entries().duplicate()
	entries.append({"id": "w2_fake", "world": 2, "base": "kapote", "rarity": 1,
		"item_level": 5, "currency": "coins", "price": 1})
	var ids: Array = []
	for e in Tao.stock(save, entries):
		ids.append(e.id)
	assert_false("w2_fake" in ids)
	assert_true("w1_kapote_rare" in ids)
	assert_eq(ids.size(), Db.shop_entries().size())


func test_world_one_stock_matches_the_menu() -> void:
	var s := Tao.stock(save)
	assert_eq(s.size(), 11)
	var coins_120 := 0
	var coins_300 := 0
	var crystals_15 := 0
	for e in s:
		if e.currency == "coins" and e.price == 120 and e.rarity == 0:
			coins_120 += 1
		elif e.currency == "coins" and e.price == 300 and e.rarity == 1:
			coins_300 += 1
		elif e.currency == "crystals" and e.price == 15 and e.rarity == 2:
			crystals_15 += 1
	assert_eq([coins_120, coins_300, crystals_15], [3, 5, 3])


func test_chest_item_fits_hero() -> void:
	var stage := {"item_level": 3}
	for hero in Roster.HERO_IDS:
		for n in 100:
			var it := LootRoller.new(rng).roll_chest(stage, hero)
			if not it.can_equip(hero):
				fail_test("%s got %s" % [hero, it.base_id])
				return
	pass_test("all wearable")
	var w := LootRoller.new(rng)
	for n in 100:
		var it := w.roll_chest(stage, "nene")
		if it.slot() == "weapon":
			assert_true(it.can_equip("nene"))
			assert_eq(it.base_id, "bayabas_tirador")
			return
