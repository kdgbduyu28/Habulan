extends GutTest
## The enemy roster on the test-enemies fixture (Ruling 1): melee husks and the elite, resin,
## navmesh chase (Task 8). Each test frees the enemies it doesn't use.

var level: Level


func _load(hero_id: String, keep: Array) -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-enemies", hero_id)
	for e in level.get_node("Enemies").get_children():
		if not keep.has(str(e.name)):
			e.queue_free()
	await wait_physics_frames(3)


func after_each() -> void:
	get_tree().paused = false


func _enemy(id: String) -> Enemy:
	return level.get_node("Enemies/" + id) as Enemy


func _cell(col: int, row: int) -> Vector3:
	return level.layout.world_pos(float(col), float(row), 0.0)


func test_husk_swing_hits_wide() -> void:
	await _load("totoy", ["husk"])
	var e := _enemy("husk")
	e.target = null  # nothing turns it toward the hero: the swing stays on its own axis (-Z)
	var off := deg_to_rad(60.0)
	level.hero.global_position = e.global_position + Vector3(sin(off) * 2.4, 0.05, -cos(off) * 2.4)
	await wait_physics_frames(2)
	e.force_state("windup")
	await wait_seconds(1.7)
	assert_eq(level.hero.vitals.quarters, 9, "4 quarters x 0.75 from a hit 60 degrees off-axis at 2.4 m")


func test_elite_scaled_and_two_tells() -> void:
	await _load("totoy", ["elite"])
	var e := _enemy("elite")
	assert_almost_eq(e.size_mult, 1.6, 0.001)
	assert_almost_eq(e.lock_point().y - e.global_position.y, Enemy.HEAD_HEIGHT * 1.6, 0.001)
	var fig := e.get_node("Figure") as Figure
	assert_almost_eq(fig.body().scale.x, Enemy.FIGURE_HEIGHT * 1.6 / Figure.BASE_HEIGHT, 0.001)
	e.target = null
	watch_signals(e)
	e.force_state("windup")
	# windup 1.0 -> attack 0.25 -> second windup 0.7 (long enough to outlast the hero's
	# invulnerability) -> attack 0.25 -> recover
	await wait_seconds(1.9)
	assert_signal_emit_count(e, "windup_started", 2, "the elite flashes a second tell")
	await wait_seconds(0.6)
	assert_eq(e.state(), "recover", "after two swings it recovers")
	assert_signal_emit_count(e, "windup_started", 2, "only once more")


func test_elite_second_swing_lands_after_hero_invulnerability() -> void:
	await _load("totoy", ["elite"])
	var e := _enemy("elite")
	e.target = null
	# The fixture puts the elite one cell from the north wall: turn it to swing south (+Z) so
	# the hero stands on open floor instead of on the wall's edge.
	e._facing = PI
	e.rotation.y = PI
	var stand := e.global_position + Vector3(0.0, 0.05, 2.0)
	level.hero.global_position = stand
	await wait_physics_frames(2)
	var times: Array = []
	level.hero.hurt.connect(func(_q: int) -> void: times.append(Time.get_ticks_msec()))
	# The first hit's knock would carry the hero out of reach: stand back in before swing two.
	e.windup_started.connect(func() -> void:
		if times.size() == 1:
			level.hero.global_position = stand)
	e.force_state("windup")
	await wait_seconds(2.4)
	assert_eq(times.size(), 2, "both swings of the combo hurt")
	if times.size() == 2:
		var gap := float(times[1] - times[0]) / 1000.0
		assert_gt(gap, Hero.INVULN_TIME, "the second hit lands after the hero's invulnerability ends")


func test_restagger_keeps_the_timer() -> void:
	await _load("totoy", ["imp_open"])
	var e := _enemy("imp_open")
	var info := HitInfo.new()
	info.team = "hero"
	info.damage = 0
	info.stagger = 999
	e.take_hit(info)
	assert_eq(e.state(), "stagger")
	await wait_seconds(0.3)
	var t: float = e._state_time
	e.take_hit(info)
	assert_gte(e._state_time, t, "a hit while staggered does not restart the stagger timer")


func test_resin_slows() -> void:
	await _load("totoy", ["imp_open"])
	var e := _enemy("imp_open")
	e.global_position = _cell(18, 4) + Vector3.UP * 0.05
	await wait_physics_frames(2)
	var info := HitInfo.new()
	info.team = "hero"
	info.source = "shot"
	info.element = "resin"
	info.damage = 0
	info.stagger = 0
	info.slow = 0.4
	info.slow_time = 3.0
	e.take_hit(info)
	assert_almost_eq(e.speed_mult(), 0.4, 0.001)
	e.alert()
	await wait_seconds(0.3)
	var v := Vector3(e.velocity.x, 0.0, e.velocity.z).length()
	assert_almost_eq(v, 3.5 * 0.4, 0.15, "chases at 40% speed")
	await wait_seconds(2.9)
	assert_almost_eq(e.speed_mult(), 1.0, 0.001, "the slow wears off")


func test_nav_region_baked() -> void:
	await _load("totoy", [])
	var nav := level.world.get_node_or_null("Nav") as NavigationRegion3D
	assert_not_null(nav)
	assert_not_null(nav.navigation_mesh)
	assert_gt(nav.navigation_mesh.get_polygon_count(), 0)


func test_imp_paths_around_wall() -> void:
	await _load("totoy", ["imp_l"])
	var e := _enemy("imp_l")
	e.alert()
	await wait_seconds(3.0)
	assert_lt(e.global_position.distance_to(level.hero.global_position), 3.0,
			"round the L-wall, not stuck against it")


# --- bats and wisps (Task 9) -------------------------------------------------------------------


## Puts the hero on a cell of row 6 facing west (-X), toward the free floor at lower columns.
func _hero_west(col: int, row: int) -> void:
	level.hero.global_position = _cell(col, row) + Vector3.UP * 0.05
	level.hero.facing = PI / 2.0
	level.hero.rotation.y = PI / 2.0
	level.hero.velocity = Vector3.ZERO


func test_bat_dives_and_recovers() -> void:
	await _load("totoy", ["bat"])
	var e := _enemy("bat")
	assert_true(e is Bat)
	_hero_west(14, 6)
	e.global_position = level.hero.global_position + Vector3(-4.0, 2.5, 0.0)
	await wait_physics_frames(2)
	e.force_state("windup")
	await wait_seconds(0.6)
	assert_eq(e.state(), "dive")
	await wait_seconds(0.7)
	assert_eq(e.state(), "recover")
	assert_lt(level.hero.vitals.quarters, 12, "the dive hit the hero")


func test_gust_cancels_bat_dive() -> void:
	await _load("teks", ["bat"])
	var e := _enemy("bat")
	_hero_west(14, 6)
	e.global_position = level.hero.global_position + Vector3(-3.0, 2.5, 0.0)
	await wait_physics_frames(2)
	var kit := level.hero.kit as TeksKit
	while kit.current_spell() != "gust":
		kit.skill()
	e.force_state("dive")
	assert_true(kit.cast_spell("gust"))
	assert_eq(e.state(), "stagger", "gust knocks it out of the dive")
	await wait_seconds(0.7)
	assert_eq(e.state(), "recover")


func test_an_unlit_wisp_can_be_seen_and_locked() -> void:
	await _load("totoy", ["wisp"])
	var e := _enemy("wisp") as Wisp
	assert_not_null(e)
	await wait_physics_frames(2)
	assert_false(e.is_lit(), "a ghost in the dark")
	assert_gt(Wisp.HIDDEN_ALPHA, 0.5, "and still easy to see")
	assert_true(e.is_in_group("lockable"))
	var info := HitInfo.new()
	info.team = "hero"
	info.source = "shot"
	info.element = "spark"
	info.damage = 1
	e.take_hit(info)
	assert_true(e.is_alive(), "hits land on an unlit wisp")
	assert_eq(e.hp, 19)
	assert_true(e.is_lit(), "lit by the spark")
	assert_true(e.is_in_group("lockable"))


func test_carried_lit_torch_lights_wisp() -> void:
	await _load("totoy", ["wisp"])
	var e := _enemy("wisp") as Wisp
	e.target = null
	await wait_physics_frames(2)
	assert_false(e.is_lit(), "a ghost in the dark")
	var torch := Torch.new()
	torch.setup({"id": "carried", "lit": true})
	level.world.get_node("Objects").add_child(torch)
	assert_true(torch.is_in_group("light_source"), "a lit torch is a light source")
	level.hero.global_position = e.global_position + Vector3(2.0, 0.05 - Wisp.FLOAT_Y, 0)
	await wait_physics_frames(2)
	torch.interact(level.hero)
	await wait_physics_frames(4)
	assert_eq(torch.get_parent(), level.hero, "carried in the hand")
	assert_true(e.is_lit(), "the carried torch lights it within 4 m")
	assert_true(e.is_in_group("lockable"))
	torch.interact(level.hero)
	await wait_physics_frames(3)
	torch.global_position = e.global_position + Vector3(9.0, 0.05 - Wisp.FLOAT_Y, 0)
	level.hero.global_position = e.global_position + Vector3(9.0, 0.05 - Wisp.FLOAT_Y, 1.0)
	await wait_physics_frames(3)
	assert_false(e.is_lit(), "the dropped torch is 9 m away: dark again")


func test_wisp_sinks_during_recover() -> void:
	await _load("totoy", ["wisp"])
	var e := _enemy("wisp") as Wisp
	e.target = null
	await wait_seconds(2.5)  # it eases up from the spawn height
	var floor_y := e._floor_y()
	assert_almost_eq(e.global_position.y - floor_y, Wisp.FLOAT_Y, 0.2, "floats high")
	e.force_state("recover")
	await wait_seconds(1.0)
	assert_almost_eq(e.global_position.y - floor_y, Wisp.RECOVER_Y, 0.2, "sunk into melee reach")
	e.force_state("drift")
	await wait_seconds(1.0)
	assert_gt(e.global_position.y - floor_y, 1.4, "rises again after recovering")


func test_wisp_orb_blocked_by_lid() -> void:
	await _load("totoy", ["wisp"])
	var e := _enemy("wisp") as Wisp
	_hero_west(14, 6)
	e.global_position = _cell(10, 6) + Vector3.UP * Wisp.FLOAT_Y
	await wait_physics_frames(2)
	(level.hero.kit as TotoyKit).guard(true)
	await wait_seconds(0.5)  # past the timed-block window: a plain block
	e.force_state("windup")
	await wait_seconds(1.05)
	assert_true(is_instance_valid(e.last_orb), "the orb is in flight")
	assert_eq(e.last_orb.info.source, "spell")
	await wait_seconds(1.4)  # 8 m at 7 m/s lands near 1.95 s; stamina regen waits 0.8 s after
	assert_false(is_instance_valid(e.last_orb), "spent on the lid")
	assert_eq(level.hero.vitals.quarters, 12, "the lid blocked it")
	assert_lt(level.hero.vitals.stamina, Vitals.STAMINA_MAX, "a plain block costs stamina")


# --- spirit nest (Task 10) ---------------------------------------------------------------------


func _nest() -> SpiritNest:
	return level.world.get_node("Objects/nest") as SpiritNest


func _hit(damage: int) -> HitInfo:
	var info := HitInfo.new()
	info.team = "hero"
	info.source = "melee"
	info.damage = damage
	return info


## Wakes the nest (hero 6 m away, within its 8 m) and waits, frame by frame, for the first wave
## to appear after the 1 s pulse. Returns in the physics frame the wave spawned.
func _wake_nest() -> SpiritNest:
	await _load("totoy", [])
	var nest := _nest()
	assert_not_null(nest)
	assert_eq(nest.rules.phase, "closed")
	level.hero.global_position = _cell(22, 4) + Vector3.UP * 0.05
	var woke_at := -1
	var start := Engine.get_physics_frames()
	while nest.spawned.is_empty() and Engine.get_physics_frames() - start < 240:
		if woke_at < 0 and nest.rules.started:
			woke_at = Engine.get_physics_frames()
		await wait_physics_frames(1)
	assert_gt(woke_at, -1, "the hero wakes the nest")
	var pulse := float(Engine.get_physics_frames() - woke_at) / float(Engine.physics_ticks_per_second)
	assert_gt(pulse, 0.9, "the 1 s pulse comes first")
	return nest


func test_nest_spawns_wave_and_opens_after_clear() -> void:
	var nest: SpiritNest = await _wake_nest()
	assert_eq(nest.spawned.size(), 1, "wave 0 is one imp")
	assert_eq(nest.rules.phase, "closed")
	var d := nest.spawned[0].global_position - nest.global_position
	d.y = 0.0
	assert_almost_eq(d.length(), SpiritNest.SPAWN_RADIUS, 0.3, "spawned on the ring (checked the frame it appears)")
	nest.take_hit(_hit(10))
	assert_eq(nest.hp, 30, "closed: a clink, no damage")
	nest.spawned[0].take_hit(_hit(999))
	await wait_physics_frames(2)
	assert_eq(nest.rules.phase, "open")
	assert_true(nest.is_weak_exposed())
	nest.take_hit(_hit(10))
	assert_eq(nest.hp, 20)
	await wait_seconds(3.2)
	assert_eq(nest.rules.phase, "spawning", "open time ran out: the next wave comes")


func test_nest_death_opens_linked_gate() -> void:
	var nest: SpiritNest = await _wake_nest()
	var gate := level.world.get_node("Objects/nest_gate") as Gate
	assert_false(gate.is_open())
	nest.spawned[0].take_hit(_hit(999))
	await wait_physics_frames(2)
	watch_signals(nest)
	nest.take_hit(_hit(30))
	assert_false(nest.is_alive())
	assert_true(nest.is_active())
	assert_signal_emitted_with_parameters(nest, "active_changed", [true])
	assert_false(nest.is_in_group("lockable"))
	await wait_physics_frames(3)
	assert_true(gate.is_open(), "the nest's death opens its gate")
