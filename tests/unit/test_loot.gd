extends GutTest

const ROLLS := 2000

var rng: RandomNumberGenerator
var roller: LootRoller
var d1: Dictionary
var d2: Dictionary


func before_each() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 7
	roller = LootRoller.new(rng)
	d1 = Db.dungeon("punso_ng_duwende")
	d2 = Db.dungeon("kweba_sa_sapa")


func test_boss_never_common() -> void:
	for n in ROLLS:
		var it := roller.roll_item("boss", d2, "mage", "u%d" % n)
		assert_not_null(it)
		if it.rarity == Item.Rarity.COMMON:
			fail_test("boss dropped a common")
			return
	pass_test("no commons")


func test_boss_drop_is_usable_by_hero() -> void:
	for n in 500:
		var it := roller.roll_item("boss", d1, "archer", "u%d" % n)
		if not it.can_equip("archer"):
			fail_test("boss dropped %s for archer" % it.base_id)
			return
	pass_test("all usable")


func test_rarity_clamped_to_max_rarity() -> void:
	for n in ROLLS:
		var it := roller.roll_item("boss", d1, "barbarian", "u%d" % n)
		if it.rarity > int(d1.max_rarity):
			fail_test("rarity %d over D1 max" % it.rarity)
			return
	pass_test("clamped")


func test_affix_counts_by_rarity() -> void:
	for n in ROLLS:
		var it := roller.roll_item("chest", d2, "barbarian", "u%d" % n)
		assert_eq(it.affixes.size(), [0, 1, 2, 3][it.rarity])
		var ids := {}
		for a in it.affixes:
			if ids.has(a.id):
				fail_test("duplicate affix %s" % a.id)
				return
			ids[a.id] = true


func test_legendary_has_effect_for_class() -> void:
	var seen := 0
	for n in ROLLS:
		var it := roller.roll_item("boss", d2, "mage", "u%d" % n)
		if it.rarity == Item.Rarity.LEGENDARY:
			seen += 1
			assert_ne(it.legendary_id, "")
			assert_eq(Db.legendaries()[it.legendary_id]["class"], "mage")
	assert_gt(seen, 0, "some legendaries over %d boss rolls" % ROLLS)


func test_ambient_never_drops_gear() -> void:
	for n in ROLLS:
		assert_null(roller.roll_item("ambient", d2, "barbarian"))


func test_normal_drop_rate_near_12_percent() -> void:
	var drops := 0
	for n in ROLLS:
		if roller.roll_item("normal", d2, "barbarian", "u%d" % n) != null:
			drops += 1
	assert_between(drops, int(ROLLS * 0.09), int(ROLLS * 0.15))


func test_item_level_near_recommended() -> void:
	for n in 300:
		var it := roller.roll_item("boss", d2, "mage", "u%d" % n)
		assert_between(it.item_level, 4, 6)


func test_item_roundtrip_dict() -> void:
	var it := roller.roll_item("boss", d2, "barbarian", "abc")
	var back := Item.from_dict(it.to_dict())
	assert_eq(back.uid, it.uid)
	assert_eq(back.base_id, it.base_id)
	assert_eq(back.rarity, it.rarity)
	assert_eq(back.item_level, it.item_level)
	assert_eq(back.affixes, it.affixes)
	assert_eq(back.legendary_id, it.legendary_id)


func test_gold_by_source() -> void:
	for n in 200:
		assert_between(roller.roll_gold(d1, "normal"), 2, 5)
		assert_between(roller.roll_gold(d1, "boss"), 30, 75)
