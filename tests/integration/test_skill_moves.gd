extends GutTest
## The new move at the end of each skill branch, in a level: it works once learned, and not before.

var level: Level


func _start(hero: String, moves: Array) -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", hero)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	for m in moves:
		level.hero.kit.stats["move_" + str(m)] = 1.0
	level.hero.facing = 0.0
	await wait_physics_frames(3)


## A foe that stands still, `at` metres from the hero.
func _foe(at: Vector3) -> Enemy:
	var e := level.spawn_enemy("root_husk", level.hero.global_position + at + Vector3.UP * 0.1)
	e.max_hp = 500
	e.hp = 500
	e.set_physics_process(false)
	return e


func test_every_branch_ends_in_a_move_the_loadout_carries() -> void:
	for hero in Db.HERO_IDS:
		for b: Dictionary in Skills.branches(hero):
			var last: Dictionary = b.skills[3]
			assert_true(bool(last.get("new_move", false)), str(last.id))
			var s := SaveGame.new()
			s.profile.level = 30
			for sk: Dictionary in b.skills:
				Skills.learn(s, hero, str(sk.id))
			var got := Loadout.build(s, hero).kit_stats.keys().filter(func(k: String) -> bool: return k.begins_with("move_"))
			assert_eq(got.size(), 1, str(last.id))


func test_ground_breaker_reaches_the_one_behind() -> void:
	for learned in [false, true]:
		await _start("totoy", ["quake"] if learned else [])
		var behind := _foe(Vector3(0, 0, 2.0))
		await wait_physics_frames(2)
		level.hero.kit.heavy()
		await wait_physics_frames(40)
		assert_eq(behind.hp < 500, learned)


func test_payback_throws_back_a_crowd() -> void:
	await _start("totoy", ["payback"])
	var a := _foe(Vector3(0, 0, -1.6))
	var b := _foe(Vector3(1.6, 0, 0.6))
	await wait_physics_frames(2)
	level.hero.kit.guard(true)
	var blow := HitInfo.new()
	blow.from_pos = a.global_position
	blow.attacker = a
	level.hero.take_hit(blow)
	assert_lt(a.hp, 500)
	assert_lt(b.hp, 500)


func test_the_last_wall_stands_once_a_try() -> void:
	await _start("totoy", ["last_stand"])
	var hero := level.hero
	hero.take_damage(99)
	assert_eq(hero.vitals.quarters, 1)
	hero._invuln_t = 0.0
	hero.take_damage(99)
	assert_true(hero.vitals.is_dead())


func test_a_pebble_goes_clean_through() -> void:
	for learned in [false, true]:
		await _start("nene", ["pierce"] if learned else [])
		var near := _foe(Vector3(0, 0, -3.0))
		var far := _foe(Vector3(0, 0, -5.0))
		await wait_physics_frames(2)
		level.hero.kit._fire(Vector3.FORWARD)
		await wait_physics_frames(30)
		assert_lt(near.hp, 500)
		assert_eq(far.hp < 500, learned)


func test_firecracker_hurts_the_neighbour() -> void:
	await _start("nene", ["spark_burst"])
	while level.hero.kit.current_ammo() != "spark":
		level.hero.kit.skill()
	var near := _foe(Vector3(0, 0, -3.0))
	var beside := _foe(Vector3(1.7, 0, -3.0))
	await wait_physics_frames(2)
	level.hero.kit._fire(Vector3.FORWARD)
	await wait_physics_frames(30)
	assert_lt(near.hp, 500)
	assert_lt(beside.hp, 500)
	assert_eq(500 - near.hp, 500 - beside.hp, "one hit each")


func test_a_shot_after_a_dodge_is_stronger_once() -> void:
	await _start("nene", ["dodge_shot"])
	var kit: HeroKit = level.hero.kit
	kit.dodge()
	kit._fire(Vector3.FORWARD)
	var strong: int = kit.last_shot.info.damage
	kit._shot_cd = 0.0
	kit._fire(Vector3.FORWARD)
	assert_gt(strong, kit.last_shot.info.damage)


func test_the_spark_leaps_on() -> void:
	await _start("teks", ["chain"])
	var near := _foe(Vector3(0, 0, -3.0))
	var other := _foe(Vector3(3.0, 0, -4.0))
	await wait_physics_frames(2)
	level.hero.kit._fire_spark(Vector3.FORWARD)
	await wait_physics_frames(50)
	assert_lt(near.hp, 500)
	assert_lt(other.hp, 500)
	assert_lt(500 - other.hp, 500 - near.hp)


func test_a_kill_gives_focus_back() -> void:
	await _start("teks", ["soul"])
	var focus: Focus = level.hero.vitals.focus
	focus.value = 10.0
	var e := _foe(Vector3(0, 0, -3.0))
	await wait_physics_frames(2)
	e.die()
	await wait_seconds(Enemy.DEATH_TIME + 0.2)  # it counts once the death has played
	assert_gt(focus.value, 24.9)
