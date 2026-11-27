extends GutTest
## data/heroes.json: three heroes, 3D shape only (no 2D base / growth / abilities / powerups).


func test_three_heroes() -> void:
	assert_eq(Db.heroes().keys(), ["totoy", "nene", "teks"])
	assert_eq(Array(Db.HERO_IDS), ["totoy", "nene", "teks"])


func test_heroes_have_card_and_kit_fields() -> void:
	var colours := {"totoy": "#c8372d", "nene": "#e0a526", "teks": "#6b3fa0"}
	for id in Db.HERO_IDS:
		var d := Db.hero_def(id)
		for k in ["name", "role", "blurb", "color", "kit"]:
			assert_ne(str(d.get(k, "")), "", "%s %s" % [id, k])
		assert_eq(str(d.color), colours[id], "%s colour" % id)
		assert_eq(str(d.kit), id, "%s kit" % id)
		assert_true(d.get("kit_stats") is Dictionary and not (d.kit_stats as Dictionary).is_empty(), "%s kit_stats" % id)
		assert_true(d.get("puzzle") is Dictionary, "%s puzzle" % id)
		for old in ["base", "growth", "abilities", "powerups"]:
			assert_false(d.has(old), "%s has no 2D key %s" % [id, old])
	assert_false(Db.heroes().has("powerups"))


func test_card_roles() -> void:
	assert_eq(Db.hero_def("totoy").role, "Front-line defender")
	assert_eq(Db.hero_def("nene").role, "Precision fighter")
	assert_eq(Db.hero_def("teks").role, "Magic and support")
