extends GutTest

const ROLLS := 1000

var rng: RandomNumberGenerator
var roller: LootRoller
var stage := {"item_level": 4}


func before_each() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 7
	roller = LootRoller.new(rng)


func test_chest_never_common() -> void:
	for n in ROLLS:
		if roller.roll_chest(stage, "teks").rarity == Item.Rarity.COMMON:
			fail_test("chest dropped a common")
			return
	pass_test("no commons")


func test_chest_item_is_usable_by_hero() -> void:
	for hero in Roster.HERO_IDS:
		for n in 300:
			var it := roller.roll_chest(stage, hero)
			if not it.can_equip(hero):
				fail_test("chest dropped %s for %s" % [it.base_id, hero])
				return
	pass_test("all usable")


func test_chest_uses_stage_item_level() -> void:
	for n in 100:
		assert_eq(roller.roll_chest(stage, "totoy").item_level, 4)


func test_affix_counts_by_rarity() -> void:
	for n in ROLLS:
		var rarity := n % 4
		var it := roller.make_item("kapote", rarity, 3, "u%d" % n)
		assert_eq(it.affixes.size(), [0, 1, 2, 3][rarity])
		var ids := {}
		for a in it.affixes:
			if ids.has(a.id) or not Db.affixes().has(a.id):
				fail_test("duplicate or unknown affix %s" % a.id)
				return
			ids[a.id] = true


func test_make_item_fields() -> void:
	var it := roller.make_item("salakot", 1, 5)
	assert_eq(it.base_id, "salakot")
	assert_eq(it.rarity, 1)
	assert_eq(it.item_level, 5)
	assert_ne(it.uid, "")


func test_all_chest_rarities_appear() -> void:
	var seen := {}
	for n in ROLLS:
		seen[roller.roll_chest(stage, "nene").rarity] = true
	assert_true(seen.has(1) and seen.has(2) and seen.has(3))


func test_item_roundtrip_dict() -> void:
	var it := roller.make_item("anting_anting", 3, 2, "abc")
	var back := Item.from_dict(it.to_dict())
	assert_eq(back.uid, it.uid)
	assert_eq(back.base_id, it.base_id)
	assert_eq(back.rarity, it.rarity)
	assert_eq(back.item_level, it.item_level)
	assert_eq(back.affixes, it.affixes)


func test_old_legendary_key_ignored() -> void:
	var d := roller.make_item("kamiseta", 3, 1, "x").to_dict()
	d["legendary_id"] = "old_thing"
	var back := Item.from_dict(d)
	assert_eq(back.base_id, "kamiseta")
	assert_false(back.to_dict().has("legendary_id"))


func test_base_slots_and_heroes() -> void:
	var bases := Db.item_bases()
	assert_eq(bases.size(), 8)
	assert_eq(bases.goma_tsinelas.heroes, ["totoy"])
	assert_eq(bases.salakot.slot, "accessory")
	var it := roller.make_item("lumang_teks", 0, 1)
	assert_true(it.can_equip("teks"))
	assert_false(it.can_equip("nene"))
	assert_eq(it.display_name(), "Lumang Teks")


func test_sell_pays_coins_and_refuses_worn() -> void:
	var save := SaveGame.new()
	var it := roller.make_item("kapote", 1, 2, "k1")
	save.stash.add(it)
	save.roster.equip("nene", "k1", save.stash)
	assert_eq(Shop.sell(save, "k1"), 0)
	save.roster.unequip("nene", "armour")
	assert_eq(Shop.sell(save, "k1"), 27)  # (5 + 2*2) * 3
	assert_eq(save.coins, 27)
