extends GutTest


func _layout() -> StageLayout:
	return StageLayout.from_dict({
		"id": "t", "length": 5000,
		"ground": [[0, 1000, 600], [1400, 5000, 600]],
	})


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	return r


func test_expand_counts_and_interval() -> void:
	var items := SpawnQueue.expand([{"enemy": "bat", "count": 3, "from": "left", "interval": 0.5}])
	assert_eq(items.size(), 3)
	assert_eq(items[0].enemy, "bat")
	assert_eq(items[0].wait, 0.5)


func test_expand_both_alternates_sides() -> void:
	var items := SpawnQueue.expand([{"enemy": "crawler", "count": 4, "from": "both"}])
	assert_eq([items[0].from, items[1].from, items[2].from], ["left", "right", "left"])


func test_expand_defaults() -> void:
	var items := SpawnQueue.expand([{"enemy": "bat"}], 0.4)
	assert_eq(items.size(), 1)
	assert_eq(items[0].from, "right")
	assert_eq(items[0].wait, 0.4)


func test_queue_releases_with_waits() -> void:
	var q := SpawnQueue.new()
	q.push_all(SpawnQueue.expand([{"enemy": "bat", "count": 3, "interval": 1.0}]))
	assert_eq(q.step(0.1, 0, 20).size(), 1, "first goes out at once")
	assert_eq(q.step(0.5, 0, 20).size(), 0)
	assert_eq(q.step(0.5, 0, 20).size(), 1)
	assert_eq(q.size(), 1)


func test_queue_holds_at_cap_and_resumes() -> void:
	var q := SpawnQueue.new()
	q.push_all(SpawnQueue.expand([{"enemy": "bat", "count": 5, "interval": 0.0}]))
	assert_eq(q.step(0.1, 18, 20).size(), 2, "only two slots free")
	assert_eq(q.step(0.1, 20, 20).size(), 0)
	assert_eq(q.size(), 3)
	assert_eq(q.step(0.1, 19, 20).size(), 1, "a death frees a slot")


func test_queue_no_burst_after_blocked() -> void:
	var q := SpawnQueue.new()
	q.push_all(SpawnQueue.expand([{"enemy": "bat", "count": 4, "interval": 1.0}]))
	q.step(0.0, 0, 20)
	for i in 10:
		q.step(1.0, 20, 20)  # blocked at the cap for 10 s
	assert_eq(q.step(0.016, 0, 20).size(), 1, "one at a time once free")


func test_due_triggers_fire_once() -> void:
	var spawns := [{"at": 1000}, {"at": 2000}]
	var fired := [false, false]
	assert_eq(Spawner.due_triggers(spawns, fired, 900.0), [] as Array[int])
	assert_eq(Spawner.due_triggers(spawns, fired, 1000.0), [0] as Array[int])
	fired[0] = true
	assert_eq(Spawner.due_triggers(spawns, fired, 2500.0), [1] as Array[int])


func test_arena_starts_200_past_from() -> void:
	var arenas := [{"from": 3000, "to": 4300}]
	assert_eq(Spawner.arena_to_start(arenas, [false], 3199.0), -1)
	assert_eq(Spawner.arena_to_start(arenas, [false], 3200.0), 0)
	assert_eq(Spawner.arena_to_start(arenas, [true], 3500.0), -1, "done arenas never restart")


func test_spawn_just_off_the_edges() -> void:
	var lay := _layout()
	var l := Spawner.spawn_point(lay, false, "left", 300.0, 1280.0, _rng())
	assert_eq(l.pos.x, 260.0)
	assert_eq(l.pos.y, 599.0)
	var r := Spawner.spawn_point(lay, false, "right", 300.0, 1280.0, _rng())
	assert_eq(r.pos.x, 1620.0)


func test_wide_view_spawns_beyond_view() -> void:
	var r := Spawner.spawn_point(_layout(), true, "right", 0.0, 1600.0, _rng())
	assert_eq(r.pos.x, 1640.0)
	assert_lt(r.pos.y, 600.0)


func test_top_drops_from_above_inside_view() -> void:
	var p := Spawner.spawn_point(_layout(), false, "top", 100.0, 800.0, _rng())
	assert_eq(p.pos.y, -60.0)
	assert_between(p.pos.x, 100.0, 900.0)
	assert_false(p.rise)


func test_ground_rises_on_ground_inside_view() -> void:
	var p := Spawner.spawn_point(_layout(), false, "ground", 100.0, 800.0, _rng())
	assert_true(p.rise)
	assert_eq(p.pos.y, 599.0)


func test_edge_over_gap_walks_inward_to_ground() -> void:
	# View right edge at 1100 + 40 is inside the 1000..1400 gap; a walker is moved inward.
	var p := Spawner.spawn_point(_layout(), false, "right", 0.0, 1100.0, _rng())
	assert_false(p.is_empty())
	assert_true(_layout().ground_top(p.pos.x) != INF)


func test_walker_with_no_ground_is_skipped() -> void:
	var lay := StageLayout.from_dict({"ground": [[0, 100, 600]]})
	var p := Spawner.spawn_point(lay, false, "right", 5000.0, 1280.0, _rng())
	assert_true(p.is_empty())
