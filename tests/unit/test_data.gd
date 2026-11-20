extends GutTest


func _dungeon_xp(id: String) -> int:
	var d := Db.dungeon(id)
	var total := 0.0
	for room in d.rooms:
		for wave in room.waves:
			for entry in wave:
				var xp := float(Db.enemy(entry.enemy).xp)
				total += entry.count * xp * (2.5 if entry.get("elite", false) else 1.0)
	total += float(Db.enemy(d.boss).xp)
	return int(total)


func test_every_class_skill_exists() -> void:
	for c in Db.classes().values():
		assert_eq(c.skills.size(), 3)
		for s in c.skills:
			assert_true(Db.skills().has(s), "missing skill %s" % s)


func test_skill_unlock_levels_are_1_3_6() -> void:
	for c in Db.classes().values():
		var levels: Array = []
		for s in c.skills:
			levels.append(int(Db.skill(s).unlock_level))
		assert_eq(levels, [1, 3, 6])


func test_every_dungeon_enemy_exists() -> void:
	for id in Db.dungeons():
		var d: Dictionary = Db.dungeon(id)
		assert_true(Db.enemies().has(d.boss), "%s boss %s" % [id, d.boss])
		for room in d.rooms:
			for wave in room.waves:
				for entry in wave:
					assert_true(Db.enemies().has(entry.enemy), "%s enemy %s" % [id, entry.enemy])
			for cls in room.get("side_room", {}):
				assert_true(Db.classes().has(cls))


func test_slice_enemies_have_models() -> void:
	for id in ["punso_ng_duwende", "kweba_sa_sapa"]:
		for e in Db.dungeon_enemy_ids(id) + [Db.dungeon(id).boss]:
			assert_true(ResourceLoader.exists(Db.enemy(e).model), "model for %s" % e)


func test_dungeon1_full_clear_levels_1_to_4() -> void:
	var v := XpCurve.add(1, 0, _dungeon_xp("punso_ng_duwende"))
	assert_eq(v.x, 4)


func test_dungeon2_full_clear_levels_4_to_7() -> void:
	var v := XpCurve.add(4, 0, _dungeon_xp("kweba_sa_sapa"))
	assert_eq(v.x, 7)


func test_only_d1_d2_unsealed() -> void:
	var sealed: Array = []
	for id in Db.dungeon_ids():
		sealed.append(bool(Db.dungeon(id).sealed))
	assert_eq(sealed, [false, false, true, true, true, true])


func test_recommended_levels() -> void:
	var recs: Array = []
	for id in Db.dungeon_ids():
		recs.append(int(Db.dungeon(id).recommended_level))
	assert_eq(recs, [1, 4, 7, 10, 13, 16])


func test_twelve_affixes_six_legendaries_two_per_class() -> void:
	assert_eq(Db.affixes().size(), 12)
	assert_eq(Db.legendaries().size(), 6)
	var per_class := {}
	for l in Db.legendaries().values():
		per_class[l["class"]] = per_class.get(l["class"], 0) + 1
	assert_eq(per_class, {"barbarian": 2, "mage": 2, "archer": 2})


func test_every_base_has_valid_slot_and_classes() -> void:
	for id in Db.item_bases():
		var b: Dictionary = Db.item_bases()[id]
		assert_true(b.slot in ["weapon", "armour", "amulet"], id)
		for c in b.classes:
			assert_true(Db.classes().has(c), "%s class %s" % [id, c])
