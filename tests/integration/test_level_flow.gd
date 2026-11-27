extends GutTest
## Level scene flow on the dev room: spawn, enemies, fall-out, checkpoint, death, pause.

var level: Level


func before_each() -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "totoy")


func after_each() -> void:
	get_tree().paused = false


func test_dev_room_validates() -> void:
	var errors := LayoutValidator.validate(LevelLayout.parse(Db.level("dev-room")))
	assert_eq(errors.size(), 0, "validator errors: %s" % ", ".join(errors))


func test_dev_levels_validate() -> void:
	for id in ["dev-room", "dev-puzzles", "dev-enemies"]:
		var l := LevelLayout.parse(Db.level(id))
		assert_false(l.id.is_empty(), "%s loads" % id)
		var errors := LayoutValidator.validate(l)
		assert_eq(errors.size(), 0, "%s validator errors: %s" % [id, ", ".join(errors)])
	assert_true(LevelLayout.parse(Db.level("dev-puzzles")).extras_required, "dev-puzzles demands extras")
	assert_false(LevelLayout.parse(Db.level("dev-enemies")).extras_required, "dev-enemies is a combat room")


func test_dev_room_has_required_markers() -> void:
	var l := level.layout
	for t in ["start", "checkpoint", "block", "exit", "camera_volume"]:
		assert_eq(l.markers_of(t).size(), 1, "one %s marker" % t)
	assert_eq(l.markers_of("enemy").size(), 3)
	assert_eq(float((l.markers_of("camera_volume")[0] as Dictionary).get("distance")), 3.0)
	assert_eq(str((l.markers_of("block")[0] as Dictionary).get("weight")), "heavy")


func test_hero_spawns_at_start() -> void:
	var at: Array = (level.layout.markers_of("start")[0] as Dictionary).at
	var want := level.layout.world_pos(float(at[0]), float(at[1]))
	assert_lt(level.hero.global_position.distance_to(want + Vector3(0, 0.55, 0)), 0.6)


func test_enemies_spawned_from_markers() -> void:
	var n := 0
	for e in get_tree().get_nodes_in_group("lockable"):
		if level.is_ancestor_of(e):
			n += 1
	assert_eq(n, 3)


func test_fall_out_costs_one_heart_and_returns_to_safe_ground() -> void:
	var safe := level.layout.world_pos(3.0, 6.0)
	level.hero.last_safe = safe
	level.hero.global_position = Vector3(safe.x, level.layout.kill_y - 1.0, safe.z)
	await wait_physics_frames(2)
	assert_eq(level.hero.vitals.quarters, 8)
	assert_lt(level.hero.global_position.distance_to(safe), 0.6)


func test_fall_out_counts_as_damage() -> void:
	assert_eq(level.result.damage_taken_q, 0)
	var safe := level.layout.world_pos(3.0, 6.0)
	level.hero.last_safe = safe
	level.hero.global_position = Vector3(safe.x, level.layout.kill_y - 1.0, safe.z)
	await wait_physics_frames(2)
	assert_eq(level.result.damage_taken_q, 4, "a fall breaks a no-damage trial")


func test_checkpoint_sets_respawn() -> void:
	var cp := level.world.get_node("Objects/cp1") as Checkpoint
	cp.reached.emit(level.hero)
	assert_lt(level.respawn.origin.distance_to(cp.global_position), 0.1)
	assert_true(cp.active)


func test_death_respawns_with_full_hearts() -> void:
	level.hero.vitals.damage(99)
	await wait_physics_frames(80)
	assert_eq(level.hero.vitals.quarters, 12)
	assert_lt(level.hero.global_position.distance_to(level.respawn.origin), 0.6)


func test_focus_out_pauses_and_releases() -> void:
	level.touch._on_down(0, Vector2(100, 500))
	assert_eq(level.touch.active_fingers(), 1, "finger is down before focus loss")
	level.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(get_tree().paused)
	assert_eq(level.touch.active_fingers(), 0)
