extends GutTest
## The skill tree: points come from the level, branches are learned top down, a reset gives
## everything back, and the learned skills reach the hero's numbers.


func _save(level: int) -> SaveGame:
	var s := SaveGame.new()
	s.profile.level = level
	return s


func test_every_hero_has_three_branches_of_four() -> void:
	var ids := {}
	for hero in Db.HERO_IDS:
		assert_eq(Skills.branches(hero).size(), 3, hero)
		for b: Dictionary in Skills.branches(hero):
			assert_eq((b.skills as Array).size(), 4)
			for s: Dictionary in b.skills:
				assert_false(ids.has(s.id), str(s.id))
				ids[s.id] = true


func test_points_follow_the_level() -> void:
	assert_eq(Skills.free_points(_save(1), "nene"), 0)
	var s := _save(4)
	assert_eq(Skills.free_points(s, "nene"), 3)
	assert_true(Skills.learn(s, "nene", "nene_sure_aim"))
	assert_eq(Skills.free_points(s, "nene"), 2)
	assert_eq(Skills.free_points(s, "teks"), 3, "each hero has their own points")


func test_a_branch_is_learned_from_the_top() -> void:
	var s := _save(20)
	assert_false(Skills.learn(s, "totoy", "totoy_quick_wrist"))
	assert_eq(Skills.why_not(s, "totoy", "totoy_quick_wrist"), "Learn Firm grip first")
	assert_true(Skills.learn(s, "totoy", "totoy_firm_grip"))
	assert_false(Skills.learn(s, "totoy", "totoy_firm_grip"), "only once")
	assert_true(Skills.learn(s, "totoy", "totoy_quick_wrist"))


func test_too_few_points_and_unknown_skills_change_nothing() -> void:
	var s := _save(2)
	assert_true(Skills.learn(s, "teks", "teks_crisp_cards"))
	assert_eq(Skills.why_not(s, "teks", "teks_quick_flick"), "Needs 2 more points")
	assert_false(Skills.learn(s, "teks", "teks_quick_flick"))
	assert_false(Skills.learn(s, "teks", "nene_sure_aim"))


func test_reset_gives_every_point_back_to_that_hero_only() -> void:
	var s := _save(5)
	Skills.learn(s, "nene", "nene_sure_aim")
	Skills.learn(s, "nene", "nene_fast_hands")
	Skills.learn(s, "totoy", "totoy_firm_grip")
	assert_true(Skills.reset(s, "nene"))
	assert_eq(Skills.free_points(s, "nene"), 4)
	assert_eq(Skills.free_points(s, "totoy"), 3)
	assert_eq(Loadout.build(s, "nene").kit_stats, Loadout.build(_save(5), "nene").kit_stats)
	assert_false(Skills.reset(s, "nene"), "nothing left to forget")


func test_every_skill_changes_its_hero() -> void:
	for hero in Db.HERO_IDS:
		for b: Dictionary in Skills.branches(hero):
			var s := _save(30)
			for sk: Dictionary in b.skills:
				var was := _numbers(Loadout.build(s, hero))
				assert_true(Skills.learn(s, hero, str(sk.id)), str(sk.id))
				assert_ne(_numbers(Loadout.build(s, hero)), was, "%s does something" % sk.id)


## What play feels: damage and stagger are whole numbers in the kits.
func _numbers(lo: Loadout) -> Array:
	var out := [lo.max_quarters, lo.stamina_max, lo.focus_max, lo.taken_mult, lo.dodge_cost, lo.dodge_mult]
	for k in lo.kit_stats:
		var v: Variant = lo.kit_stats[k]
		out.append(roundi(float(v)) if str(k).ends_with("damage") or str(k).ends_with("stagger") else v)
	return out


func test_skills_are_saved() -> void:
	var s := _save(5)
	Skills.learn(s, "teks", "teks_clear_mind")
	var back := SaveGame.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_true(Skills.learned(back, "teks", "teks_clear_mind"))
	assert_eq(Skills.free_points(back, "teks"), 3)
	assert_eq(SaveGame.from_dict({"version": 3}).skills, {}, "an older save has none yet")


func test_the_panel_learns_and_asks_before_a_reset() -> void:
	var real := Game.save
	Game.save = _save(3)
	var p := SkillsPanel.new()
	add_child_autofree(p)
	p.setup(Game.save, "teks")
	assert_true(p.reset_button.disabled)
	assert_eq(p.learn_buttons.size(), 3)
	assert_true(p.learn("teks_crisp_cards"))
	assert_false(p.reset_button.disabled)
	p.press_reset()
	assert_true(Skills.learned(Game.save, "teks", "teks_crisp_cards"), "the first press only asks")
	p.press_reset()
	assert_false(Skills.learned(Game.save, "teks", "teks_crisp_cards"))
	Game.save = real
