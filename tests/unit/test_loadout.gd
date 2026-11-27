extends GutTest
## Loadout: heroes.json + profile + upgrades + charms + difficulty -> the numbers a level uses.


func _rich() -> SaveGame:
	var s := SaveGame.new()
	s.wallet.add("gold", 5000)
	for m in Wallet.MATERIALS:
		s.wallet.add(m, 100)
	return s


func test_default_matches_heroes_json() -> void:
	for id in Db.HERO_IDS:
		var lo := Loadout.default(id)
		var def := Db.hero_def(id)
		assert_eq(lo.hero_id, id)
		var ks: Dictionary = def.kit_stats
		for k in ks:
			assert_almost_eq(float(lo.kit_stats[k]), float(ks[k]), 0.0001, "%s %s" % [id, k])
		assert_eq(lo.kit_stats.size(), ks.size(), "%s: no extra kit stats" % id)
		assert_eq(lo.max_quarters, 12)
		assert_almost_eq(lo.stamina_max, 100.0, 0.0001)
		assert_almost_eq(lo.damage_mult, 1.0, 0.0001)
		assert_almost_eq(lo.taken_mult, float(def.damage_taken_mult), 0.0001)
		assert_almost_eq(lo.dodge_cost, 25.0, 0.0001)
		assert_eq(lo.quick, [])
		assert_almost_eq(lo.focus_max, 100.0 if id == "teks" else 0.0, 0.0001, "%s focus" % id)
	assert_false(Db.hero_def("totoy").kit_stats.light_damage == 12.0, "heroes.json itself is never changed")


func test_totoy_grip_multiplies_light() -> void:
	var s := _rich()
	Upgrades.buy(s, "arnis_grip")
	Upgrades.buy(s, "hardwood_stick")
	Upgrades.buy(s, "strong_band")
	var lo := Loadout.build(s, "totoy")
	assert_almost_eq(float(lo.kit_stats.light_damage), 12.0, 0.0001, "10 x 1.2")
	assert_almost_eq(float(lo.kit_stats.heavy_damage), 31.25, 0.0001, "25 x 1.25")
	assert_almost_eq(float(lo.kit_stats.heavy_cost), 16.0, 0.0001, "20 - 4")
	assert_almost_eq(float(lo.kit_stats.sweep_damage), 15.0, 0.0001, "untouched")
	var nene := Loadout.build(s, "nene")
	assert_almost_eq(float(nene.kit_stats.pebble_damage), 10.0, 0.0001, "8 x 1.25")
	assert_almost_eq(float(Db.hero_def("totoy").kit_stats.light_damage), 10.0, 0.0001, "the table is not mutated")


func test_teks_focus_and_efficiency() -> void:
	var s := _rich()
	s.profile.add_xp(60)
	Upgrades.buy(s, "teks_focus")
	Upgrades.buy(s, "spell_efficiency")
	Upgrades.buy(s, "long_ward")
	var lo := Loadout.build(s, "teks")
	assert_almost_eq(lo.focus_max, 125.0, 0.0001, "100 + 5 (level 2) + 20")
	assert_almost_eq(lo.stamina_max, 105.0, 0.0001)
	assert_almost_eq(lo.damage_mult, 1.03, 0.0001)
	assert_almost_eq(float(lo.kit_stats.reveal_cost), 16.0, 0.0001)
	assert_almost_eq(float(lo.kit_stats.spark_cost), 12.0, 0.0001)
	assert_almost_eq(float(lo.kit_stats.gust_cost), 12.0, 0.0001)
	assert_almost_eq(float(lo.kit_stats.ward_cost), 20.0, 0.0001)
	assert_almost_eq(float(lo.kit_stats.ward_time), 4.5, 0.0001, "3 + 1.5")
	assert_almost_eq(Loadout.build(s, "nene").focus_max, 0.0, 0.0001, "only Teks has focus")


func test_heart_charm_adds_quarters() -> void:
	var s := _rich()
	s.profile.add_container()
	Charms.buy(s, "heart_charm")
	assert_eq(Loadout.build(s, "nene").max_quarters, 16, "owned is not equipped")
	Charms.equip(s, "nene", "heart_charm")
	assert_eq(Loadout.build(s, "nene").max_quarters, 20, "12 + container + charm")
	assert_eq(Loadout.build(s, "totoy").max_quarters, 16, "equipped per hero")


func test_story_difficulty_halves_taken() -> void:
	var s := _rich()
	assert_almost_eq(Loadout.build(s, "nene").taken_mult, 1.25, 0.0001)
	s.settings["difficulty"] = "story"
	assert_almost_eq(Loadout.build(s, "nene").taken_mult, 0.625, 0.0001)
	Charms.buy(s, "iron_charm")
	Charms.equip(s, "totoy", "iron_charm")
	assert_almost_eq(Loadout.build(s, "totoy").taken_mult, 0.75 * 0.85 * 0.5, 0.0001)
	Charms.buy(s, "wind_charm")
	Charms.equip(s, "teks", "wind_charm")
	var lo := Loadout.build(s, "teks")
	assert_almost_eq(lo.dodge_cost, 20.0, 0.0001)
	assert_almost_eq(float(lo.kit_stats.dodge_cost), 20.0, 0.0001, "the kit's dodge reads it")


func test_quick_cut_to_slots() -> void:
	var s := _rich()
	s.quick["totoy"] = ["rice_cake", "kakanin"]
	assert_eq(Loadout.build(s, "totoy").quick, ["rice_cake"], "1 slot to start")
	Upgrades.buy(s, "extra_quick_slot")
	assert_eq(Loadout.build(s, "totoy").quick, ["rice_cake", "kakanin"])
