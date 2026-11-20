extends GutTest
## Roster, HeroStats, RunLedger, SaveGame, Shop.

const PATH := "user://test_save.json"


func _item(uid: String, base: String, rarity := Item.Rarity.COMMON, level := 1) -> Item:
	var i := Item.new()
	i.uid = uid
	i.base_id = base
	i.rarity = rarity
	i.item_level = level
	return i


func after_each() -> void:
	for p in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# --- Roster ---
func test_all_three_heroes_start_level_1() -> void:
	var r := Roster.new()
	for c in ["barbarian", "mage", "archer"]:
		assert_eq(r.hero(c).level, 1)


func test_equip_rejects_wrong_class() -> void:
	var s := Stash.new()
	s.add(_item("b1", "bolo"))
	var r := Roster.new()
	assert_false(r.equip("mage", "b1", s))
	assert_eq(r.hero("mage").equipped.weapon, "")
	assert_true(r.equip("barbarian", "b1", s))
	assert_eq(r.hero("barbarian").equipped.weapon, "b1")


func test_equip_unknown_item_rejected() -> void:
	assert_false(Roster.new().equip("mage", "nope", Stash.new()))


func test_equip_moves_shared_item_between_heroes() -> void:
	var s := Stash.new()
	s.add(_item("a1", "katad"))
	var r := Roster.new()
	assert_true(r.equip("barbarian", "a1", s))
	assert_true(r.equip("archer", "a1", s))
	assert_eq(r.hero("barbarian").equipped.armour, "")
	assert_eq(r.hero("archer").equipped.armour, "a1")
	assert_eq(r.wearer_of("a1"), "archer")


func test_skill_rank() -> void:
	var h := HeroState.new("barbarian")
	assert_eq(h.skill_rank(0), 1)
	assert_eq(h.skill_rank(1), 0)
	h.level = 13
	assert_eq(h.skill_rank(0), 5)
	assert_eq(h.skill_rank(2), 3)
	h.level = 20
	assert_eq(h.skill_rank(2), 5)


# --- HeroStats ---
func test_level_growth_and_gear() -> void:
	var s := Stash.new()
	var armour := _item("a1", "damit_tela") # defence 3 at item level 1
	armour.affixes = [{"id": "defence", "value": 2.0}]
	s.add(armour)
	var r := Roster.new()
	var h := r.hero("barbarian")
	h.level = 3
	r.equip("barbarian", "a1", s)
	var st := HeroStats.compute(h, s)
	assert_almost_eq(st.defence, 10.0 + 2 * 1.2 + 3.0 + 2.0, 0.001)
	assert_almost_eq(st.max_hp, 140.0 + 2 * 14.0, 0.001)


func test_item_level_scales_base_stats() -> void:
	var it := _item("w", "bolo", Item.Rarity.COMMON, 6)
	assert_almost_eq(it.base_power(), 6.0 * 1.6, 0.001)


# --- RunLedger ---
func _ledger(items: Array) -> RunLedger:
	var l := RunLedger.new("mage", "punso_ng_duwende")
	l.xp = 120
	l.gold = 30
	l.items = items
	l.elapsed = 200.0
	return l


func test_resolve_death_keeps_xp_and_gold_drops_items() -> void:
	var save := SaveGame.new()
	var res := _ledger([_item("x", "katad")]).resolve("death", save)
	assert_eq(save.roster.hero("mage").level, 2)
	assert_eq(save.gold, 30)
	assert_eq(save.stash.size(), 0)
	assert_eq(res.lost.size(), 1)
	assert_false(save.roster.hero("mage").has_cleared("punso_ng_duwende"))


func test_resolve_retreat_keeps_items() -> void:
	var save := SaveGame.new()
	var res := _ledger([_item("x", "katad"), _item("y", "agimat")]).resolve("retreat", save)
	assert_eq(save.stash.size(), 2)
	assert_eq(res.kept.size(), 2)
	assert_eq(save.last_entrance, "punso_ng_duwende")


func test_resolve_clear_records_best_time_and_first_clear() -> void:
	var save := SaveGame.new()
	var first := _ledger([]).resolve("clear", save)
	assert_true(first.first_clear)
	var again := _ledger([])
	again.elapsed = 150.0
	var second := again.resolve("clear", save)
	assert_false(second.first_clear)
	var rec: Dictionary = save.roster.hero("mage").clears["punso_ng_duwende"]
	assert_eq(rec.count, 2)
	assert_almost_eq(float(rec.best_time), 150.0, 0.001)
	assert_true(save.bosses_beaten.has("duwende_king"))


func test_resolve_overflow_items_are_sold() -> void:
	var save := SaveGame.new()
	for n in 59:
		save.stash.add(_item("s%d" % n, "katad"))
	var extra := [_item("k", "katad"), _item("o1", "katad", Item.Rarity.RARE, 4), _item("o2", "agimat")]
	var res := _ledger(extra).resolve("retreat", save)
	assert_eq(res.kept.size(), 1)
	assert_eq(res.auto_sold.size(), 2)
	var expected := Shop.sell_price(extra[1]) + Shop.sell_price(extra[2])
	assert_eq(res.auto_sold_gold, expected)
	assert_eq(save.gold, 30 + expected)
	assert_true(save.stash.is_full())


func test_resolve_is_idempotent() -> void:
	var save := SaveGame.new()
	var l := _ledger([_item("x", "katad")])
	l.resolve("clear", save)
	var gold := save.gold
	var level := save.roster.hero("mage").level
	assert_eq(l.resolve("death", save), {})
	assert_eq(save.gold, gold)
	assert_eq(save.roster.hero("mage").level, level)
	assert_eq(save.stash.size(), 1)


# --- SaveGame ---
func test_roundtrip() -> void:
	var save := SaveGame.new()
	save.gold = 77
	save.potion_slots = 4
	save.potions = 2
	save.bestiary = {"duwende": true}
	save.active_hero = "archer"
	save.settings.music = false
	save.stash.add(_item("a1", "katad", Item.Rarity.EPIC, 5))
	save.roster.equip("archer", "a1", save.stash)
	save.roster.hero("archer").level = 6
	save.roster.hero("archer").story_seen = {"intro": true}
	assert_eq(save.save_to(PATH), OK)
	var back := SaveGame.load_from(PATH)
	assert_eq(back.gold, 77)
	assert_eq(back.potion_slots, 4)
	assert_eq(back.potions, 2)
	assert_eq(back.bestiary, {"duwende": true})
	assert_eq(back.active_hero, "archer")
	assert_false(back.settings.music)
	assert_eq(back.roster.hero("archer").equipped.armour, "a1")
	assert_eq(back.roster.hero("archer").level, 6)
	assert_eq(back.roster.hero("archer").story_seen, {"intro": true})
	assert_eq(back.stash.get_item("a1").rarity, Item.Rarity.EPIC)


func test_missing_file_starts_new() -> void:
	var s := SaveGame.load_from("user://does_not_exist.json")
	assert_eq(s.gold, 0)
	assert_eq(s.roster.hero("barbarian").level, 1)


func test_corrupt_save_backs_up_and_starts_new() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var s := SaveGame.load_from(PATH)
	assert_eq(s.gold, 0)
	assert_true(FileAccess.file_exists(PATH + ".bak"))
	assert_eq(FileAccess.get_file_as_string(PATH + ".bak"), "{not json")


func test_v0_save_migrates() -> void:
	var v0 := {"heroes": {"mage": {"class_id": "mage", "level": 5}}, "gold": 50}
	var s := SaveGame.from_dict(v0)
	assert_eq(s.gold, 50)
	assert_eq(s.roster.hero("mage").level, 5)
	assert_eq(s.to_dict().version, SaveGame.VERSION)


func test_load_resolves_active_run_as_retreat() -> void:
	var save := SaveGame.new()
	var l := _ledger([_item("r1", "katad"), _item("r2", "bolo")])
	save.active_run = l.to_dict()
	save.save_to(PATH)
	var back := SaveGame.load_from(PATH)
	assert_eq(back.active_run, {})
	assert_eq(back.stash.size(), 2)
	assert_eq(back.gold, 30)
	assert_eq(back.last_entrance, "punso_ng_duwende")
	assert_eq(back.last_result.outcome, "retreat")


func test_equipped_uid_missing_from_stash_is_cleared() -> void:
	var d := SaveGame.new().to_dict()
	d.roster.mage.equipped.weapon = "ghost"
	assert_eq(SaveGame.from_dict(d).roster.hero("mage").equipped.weapon, "")


# --- Shop ---
func test_sell_price() -> void:
	assert_eq(Shop.sell_price(_item("x", "katad", Item.Rarity.RARE, 4)), 39)
	assert_eq(Shop.sell_price(_item("x", "katad", Item.Rarity.LEGENDARY, 1)), 140)


func test_cannot_sell_equipped() -> void:
	var save := SaveGame.new()
	save.stash.add(_item("w", "bolo"))
	save.roster.equip("barbarian", "w", save.stash)
	assert_eq(Shop.sell(save, "w"), 0)
	assert_not_null(save.stash.get_item("w"))
	save.roster.unequip("barbarian", "weapon")
	assert_eq(Shop.sell(save, "w"), 7)
	assert_eq(save.gold, 7)


func test_potion_slot_upgrade_caps_at_6() -> void:
	var save := SaveGame.new()
	save.gold = 100000
	assert_eq(Shop.slot_upgrade_price(3), 200)
	assert_true(Shop.buy_potion_slot(save))
	assert_true(Shop.buy_potion_slot(save))
	assert_true(Shop.buy_potion_slot(save))
	assert_eq(save.potion_slots, 6)
	assert_false(Shop.buy_potion_slot(save))


func test_potion_slot_needs_gold() -> void:
	var save := SaveGame.new()
	save.gold = 100
	assert_false(Shop.buy_potion_slot(save))
	assert_eq(save.gold, 100)
