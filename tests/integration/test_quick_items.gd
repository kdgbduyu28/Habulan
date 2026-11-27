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
