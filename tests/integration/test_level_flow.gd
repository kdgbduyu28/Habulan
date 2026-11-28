extends GutTest
## Level scene flow on the dev room: spawn, enemies, fall-out, checkpoint, death, pause.

var level: Level


func before_each() -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "totoy")


func after_each() -> void:
	get_tree().paused = false
	_restore_save()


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


func test_checkpoint_heals_once() -> void:
	var cp := level.world.get_node("Objects/cp1") as Checkpoint
	level.hero.vitals.quarters = 5
	cp.reached.emit(level.hero)
	assert_eq(level.hero.vitals.quarters, 5 + Level.CHECKPOINT_HEAL, "the first touch heals 1 heart")
	level.hero.vitals.quarters = 5
	cp.reached.emit(level.hero)
	assert_eq(level.hero.vitals.quarters, 5, "touching it again doesn't")
	level.hero.vitals.quarters = level.hero.vitals.max_quarters - 1
	var cp2 := Checkpoint.new()
	cp2.marker_id = "cp_test"
	level.world.get_node("Objects").add_child(cp2)
	cp2.reached.connect(level._on_checkpoint.bind(cp2))
	cp2.reached.emit(level.hero)
	assert_eq(level.hero.vitals.quarters, level.hero.vitals.max_quarters, "never past full")


func test_death_respawns_with_full_hearts() -> void:
	level.hero.vitals.damage(99)
	await wait_physics_frames(80)
	assert_eq(level.hero.vitals.quarters, 12)
	assert_lt(level.hero.global_position.distance_to(level.respawn.origin), 0.6)


func test_focus_out_pauses_and_releases() -> void:
	level.touch._on_down(0, Vector2(100, 500))
	assert_eq(level.touch.active_fingers(), 1, "finger is down before focus loss")
	level.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_physics_frames(1)  # the pause is deferred so focus loss mid-build is safe
	assert_true(get_tree().paused)
	assert_not_null(level.get_node_or_null(NodePath(level._pause_menu.name)) if level._pause_menu else null, "the pause menu is shown")
	assert_eq(level.touch.active_fingers(), 0)


# --- Plan 4 Task 6: intros, objective chains, encounters, elites ------------------------------


var _flow_real_save: SaveGame = null


## Swaps in a fresh Game.save (put back by _restore_save) and loads test-flow. `seen_intro`
## marks the intro as played so it doesn't pause the level.
func _flow(seen_intro := true) -> void:
	if _flow_real_save == null:
		_flow_real_save = Game.save
	Game.save = SaveGame.new()
	if seen_intro:
		Game.save.seen["intro_1_1"] = true
	level.load_level("test-flow", "totoy")
	await wait_physics_frames(2)


func _restore_save() -> void:
	get_tree().paused = false
	if _flow_real_save != null:
		Game.save = _flow_real_save
		_flow_real_save = null


func _to_cell(col: int, row: int) -> void:
	level.hero.global_position = level.layout.world_pos(float(col), float(row)) + Vector3.UP * 0.05
	level.hero.velocity = Vector3.ZERO


func test_flow_fixture_validates() -> void:
	var errors := LayoutValidator.validate(LevelLayout.parse(Db.level("test-flow")))
	assert_eq(errors.size(), 0, "validator errors: %s" % ", ".join(errors))
	var bad := (Db.level("test-flow") as Dictionary).duplicate(true)
	(bad.markers as Array).append({"id": "enc2", "type": "encounter", "enemies": ["nobody"], "gates": ["imp1"], "at": [9, 2]})
	var errs := LayoutValidator.validate(LevelLayout.parse(bad))
	assert_eq(errs.size(), 2, "unknown ids and wrong types are reported: %s" % ", ".join(errs))


func test_intro_dialogue_once() -> void:
	await _flow(false)
	assert_not_null(level.dialogue_box, "the intro plays on the first load")
	assert_true(get_tree().paused, "over the paused level")
	assert_true(Game.save.seen.has("intro_1_1"), "remembered in save.seen")
	level.dialogue_box.skip()
	assert_null(level.dialogue_box)
	assert_false(get_tree().paused)
	level.load_level("test-flow", "totoy")
	await wait_physics_frames(1)
	assert_null(level.dialogue_box, "not again for this save")
	assert_false(get_tree().paused)
	_restore_save()


func test_objectives_advance() -> void:
	await _flow()
	assert_eq(level.objectives.size(), 2)
	assert_eq(str((level.objectives[0] as Dictionary).id), "obj_a", "ordered by `order`")
	assert_eq(level.hud.objective_text(), "Follow the footpath")
	assert_lt((level.hud.compass_target() as Vector3).distance_to(level.layout.world_pos(3.0, 2.0)), 0.1,
			"the compass follows the active one")
	_to_cell(1, 1)
	await wait_physics_frames(2)
	assert_eq(level.objective_index, 0, "4 m away: not yet")
	_to_cell(4, 2)
	await wait_physics_frames(2)
	assert_eq(level.objective_index, 1, "within 3 m the next becomes active")
	assert_eq(level.hud.objective_text(), "Enter the clearing")
	assert_lt((level.hud.compass_target() as Vector3).distance_to(level.layout.world_pos(8.0, 2.0)), 0.1)
	_restore_save()


func test_encounter_locks_and_releases() -> void:
	await _flow()
	var gate := level.world.get_node("Objects/enc_gate") as Gate
	assert_true(gate.is_open(), "an encounter gate rests open")
	var imp1 := level.get_node("Enemies/imp1") as Enemy
	var imp2 := level.get_node("Enemies/imp2") as Enemy
	level.get_node("Enemies/big").queue_free()  # not part of the encounter; keep the hero alive
	assert_eq(imp1.state(), "idle")
	_to_cell(8, 2)
	await wait_physics_frames(2)
	assert_eq(str(level.encounters[0].state), "active")
	assert_ne(imp1.state(), "idle", "the listed enemies wake")
	assert_ne(imp2.state(), "idle")
	await wait_seconds(Gate.OPEN_TIME + 0.3)
	assert_false(gate.is_open(), "the gate shuts behind the hero")
	imp1.die()
	await wait_seconds(Enemy.DEATH_TIME + 0.2)
	assert_false(gate.is_open(), "still shut with one left")
	imp2.die()
	await wait_seconds(Enemy.DEATH_TIME + 0.2)
	assert_eq(str(level.encounters[0].state), "done")
	await wait_physics_frames(2)
	assert_true(gate.is_open(), "open again once every listed enemy is dead")
	_restore_save()


func test_elite_shows_boss_bar() -> void:
	await _flow()
	var big := level.get_node("Enemies/big") as Enemy
	assert_true(big.elite)
	assert_not_null(big.get_node_or_null("EliteLabel"), "an Elite label")
	assert_eq((big.get_node("EliteLabel") as Label3D).text, "Elite")
	assert_null(level.hud.boss_node(), "no bar out of range")
	_to_cell(8, 1)
	await wait_physics_frames(2)
	assert_eq(level.hud.boss_node(), big, "the boss bar while it is in range")
	assert_eq(big.max_hp, int(Db.enemy("root_husk_elite").hp))
	_to_cell(1, 2)
	await wait_physics_frames(2)
	assert_null(level.hud.boss_node(), "gone when the hero leaves")
	_restore_save()
