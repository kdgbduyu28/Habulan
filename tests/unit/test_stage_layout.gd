extends GutTest

const SAMPLE := {
	"id": "1-1", "world": 1, "name": "Forest Edge", "difficulty": 1.0,
	"recommended_power": 25, "item_level": 1, "length": 6400, "end_x": 6300,
	"rewards": {"coins": 50, "xp": 80, "first_clear_crystals": 0},
	"ground": [[0, 1800, 600], [1960, 4000, 600]],
	"platforms": [[2300, 470, 220]],
	"checkpoints": [2000, 4200],
	"villagers": [[1500, 600], [3600, 470]],
	"boss": "", "reward_room": false,
}


func _layout() -> StageLayout:
	return StageLayout.from_dict(SAMPLE)


func test_ground_top_over_gap() -> void:
	var l := _layout()
	assert_eq(l.ground_top(1850), INF)
	assert_eq(l.ground_top(100), 600.0)


func test_respawn_point_snaps_to_ground() -> void:
	var l := _layout()
	assert_eq(l.respawn_point(1000), Vector2(1000, 599))
	assert_eq(l.respawn_point(1900), Vector2(1760, 599))


func test_villager_count() -> void:
	assert_eq(_layout().villager_count(), 2)


func test_fields_parse() -> void:
	var l := _layout()
	assert_eq(l.stage_name, "Forest Edge")
	assert_eq(l.ground.size(), 2)
	assert_eq(l.platforms[0], Vector3(2300, 470, 220))
	assert_eq(l.rewards.coins, 50)
	assert_eq(l.end_x, 6300.0)
	assert_eq(l.checkpoints.size(), 2)


func test_empty_dict_is_safe() -> void:
	var l := StageLayout.from_dict({})
	assert_eq(l.ground_top(10), INF)
	assert_eq(l.villager_count(), 0)


func test_all_world1_layouts_parse() -> void:
	var ids := Db.stage_ids(1)
	assert_gt(ids.size(), 0)
	for sid in ids:
		var l := StageLayout.from_dict(Db.stage(str(sid)))
		assert_eq(l.id, str(sid), "layout %s loads" % sid)
		if l == null:
			continue
		assert_lt(l.end_x, l.length, "%s end_x < length" % sid)
		for c in l.checkpoints:
			assert_true(_walkable(l, c), "%s checkpoint %s over ground or platform" % [sid, c])
		for v in l.villagers:
			assert_true(_walkable(l, v.x), "%s villager %s over ground or platform" % [sid, v])


func _walkable(l: StageLayout, x: float) -> bool:
	if l.ground_top(x) != INF:
		return true
	for p in l.platforms:
		if x >= p.x and x <= p.x + p.z:
			return true
	return false
