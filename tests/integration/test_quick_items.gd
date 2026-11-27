extends GutTest
## Quick-slot items in a level (Plan 3 Task 10) on a fresh Game.save.

var _real_save: SaveGame
var level: Level


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "totoy")
	for e in get_tree().get_nodes_in_group("lockable"):
		if level.is_ancestor_of(e):
			e.queue_free()
	await wait_physics_frames(1)


func after_each() -> void:
	Game.save = _real_save
	get_tree().paused = false


func _give(id: String, n: int) -> void:
	Game.save.consumables[id] = n
	assert_true(Consumables.assign_quick(Game.save, "totoy", 0, id))


func test_rice_cake_heals_4_and_decrements() -> void:
	_give("rice_cake", 2)
	level.hero.vitals.quarters = 4
	var before := Game.persist_count
	assert_true(level.use_quick(0))
	assert_eq(level.hero.vitals.quarters, 8, "one heart back")
	assert_eq(Consumables.count(Game.save, "rice_cake"), 1, "one used")
	assert_eq(int(level.result.consumables_used.get("rice_cake", 0)), 1)
	assert_gt(Game.persist_count, before, "a used item stays used")
	assert_eq(int((level.hud.quick_slots()[0] as Dictionary).count), 1, "the chip shows the count")
	level.hero.vitals.quarters = level.hero.vitals.max_quarters
	assert_false(level.use_quick(0), "not wasted at full hearts")
	assert_eq(Consumables.count(Game.save, "rice_cake"), 1)


func test_empty_slot_noop() -> void:
	level.hero.vitals.quarters = 4
	assert_false(level.use_quick(0), "nothing assigned")
	assert_false(level.use_quick(1), "a slot the hero doesn't have")
	assert_eq(level.hero.vitals.quarters, 4)
	_give("rice_cake", 1)
	Game.save.consumables.erase("rice_cake")
	assert_false(QuickItems.use(Game.save, level.hero, 0), "assigned but none carried")
	assert_eq(level.hero.vitals.quarters, 4)


func test_ward_salt_absorbs_next_hit() -> void:
	_give("ward_salt", 1)
	assert_true(level.use_quick(0))
	assert_eq(Consumables.count(Game.save, "ward_salt"), 0)
	var full := level.hero.vitals.quarters
	level.hero.take_damage(2, level.hero.global_position + Vector3(0, 0, -1))
	assert_eq(level.hero.vitals.quarters, full, "the ward takes the hit")
	assert_eq(level.hero.ward_hits, 0, "used up")
	level.hero.take_damage(2, level.hero.global_position + Vector3(0, 0, -1))
	assert_lt(level.hero.vitals.quarters, full, "the next hit lands")


# --- the Spirit Lantern (Plan 4 Task 3) --------------------------------------------------------


func _lantern_ids() -> Array:
	var out: Array = []
	for e in level.hud.quick_slots():
		out.append(str((e as Dictionary).get("id", "")))
	return out


func test_spirit_lantern_hidden_until_owned() -> void:
	assert_false(level.has_lantern())
	assert_does_not_have(_lantern_ids(), "spirit_lantern", "no lantern entry before it is owned")
	assert_eq(level.touch.lantern_slot, -1, "and no touch button")
	assert_false(level.use_lantern(), "can't be used before it is owned")
	Game.save.upgrades["spirit_lantern"] = true
	level.load_level("dev-room", "nene")
	await wait_physics_frames(1)
	assert_true(level.has_lantern())
	assert_has(_lantern_ids(), "spirit_lantern", "a fixed extra entry once owned")
	var slots := Upgrades.quick_slots(Game.save)
	assert_eq(level.hud.quick_slots().size(), mini(2, slots) + 1, "beside the consumable slots, not in one")
	assert_eq(level.touch.quick_count, mini(2, slots), "consumable buttons unchanged")
	assert_eq(level.touch.lantern_slot, mini(2, slots), "the lantern button sits after them")
	assert_eq(QuickItems.slot_item(Game.save, "nene", 0), "", "it never takes a consumable slot")


func test_spirit_lantern_reveals_6m_8s_cooldown_12() -> void:
	Game.save.upgrades["spirit_lantern"] = true
	level.load_level("test-puzzles", "totoy")
	await wait_physics_frames(1)
	var hid := level.world.get_node("Objects/hid") as HiddenPlatform
	assert_false(hid.is_revealed())
	# 14 m away: out of reach.
	level.hero.global_position = level.layout.world_pos(1.0, 1.0) + Vector3.UP * 0.05
	assert_true(level.use_lantern())
	assert_false(hid.is_revealed(), "beyond 6 m nothing shows")
	assert_almost_eq(level.lantern_cooldown(), QuickItems.LANTERN_COOLDOWN, 0.001, "12 s cooldown")
	assert_eq(QuickItems.LANTERN_COOLDOWN, 12.0)
	level.hero.global_position = level.layout.world_pos(6.0, 4.0) + Vector3.UP * 0.05
	assert_false(level.use_lantern(), "still cooling down")
	assert_false(hid.is_revealed())
	assert_false(bool((level.hud.quick_slots().back() as Dictionary).ready), "the chip is dimmed")
	level._lantern_cd = 0.02
	await wait_physics_frames(3)
	assert_true(bool((level.hud.quick_slots().back() as Dictionary).ready), "ready again")
	assert_true(level.use_lantern(), "usable again after the cooldown")
	assert_true(hid.is_revealed(), "within 6 m it reveals the hidden path")
	assert_true(hid.is_solid())
	assert_almost_eq(hid._reveal_t, QuickItems.LANTERN_TIME, 0.05, "for 8 s")
	assert_eq(QuickItems.LANTERN_RADIUS, 6.0)
	assert_eq(QuickItems.LANTERN_TIME, 8.0)
	# Teks's reveal stays stronger: 8 m and 10 s.
	var teks := Db.hero_def("teks").kit_stats as Dictionary
	assert_gt(float(teks.reveal_radius), QuickItems.LANTERN_RADIUS)
	assert_gt(float(teks.reveal_time), QuickItems.LANTERN_TIME)
