extends GutTest
## Hero kits on the dev room: Nene (Task 6). The room's imps are removed so nothing interrupts.

var level: Level


func _load(hero_id: String) -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", hero_id)
	for e in get_tree().get_nodes_in_group("lockable"):
		if level.is_ancestor_of(e):
			e.queue_free()
	await wait_physics_frames(2)


func after_each() -> void:
	for a in ["move_forward", "aim", "guard", "attack_light"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	get_tree().paused = false


func _flat_speed() -> float:
	return Vector3(level.hero.velocity.x, 0.0, level.hero.velocity.z).length()


func test_nene_gets_nene_kit() -> void:
	await _load("nene")
	assert_true(level.hero.kit is NeneKit)
	assert_eq((level.hero.kit as NeneKit).current_ammo(), "pebble")


func test_totoy_keeps_totoy_kit_and_teks_falls_back() -> void:
	await _load("totoy")
	assert_true(level.hero.kit is TotoyKit)
	await _load("teks")
	assert_true(level.hero.kit is TotoyKit, "no Teks kit yet: Totoy's is the fallback")


func test_light_chain_three_steps() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	kit.light()
	assert_eq(kit.last_move(), "jab1")
	await wait_seconds(0.3)
	kit.light()
	assert_eq(kit.last_move(), "jab2")
	await wait_seconds(0.3)
	kit.light()
	assert_eq(kit.last_move(), "kick")


func test_quick_shot_spawns_projectile_with_ammo_element() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	kit.aim(true)
	kit.aim(false)
	assert_true(is_instance_valid(kit.last_shot), "a tap fires at once")
	assert_eq(kit.last_shot.get_parent(), level)
	assert_eq(kit.last_shot.info.source, "shot")
	assert_eq(kit.last_shot.info.element, "pebble")
	assert_false(kit.is_aiming(), "a tap never enters aim mode")
	kit.skill()
	await wait_seconds(0.4)
	kit.aim(true)
	kit.aim(false)
	assert_true(is_instance_valid(kit.last_shot))
	assert_eq(kit.last_shot.info.element, "seed")


func test_skill_cycles_ammo() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	var seen: Array = []
	for i in 4:
		kit.skill()
		seen.append(kit.current_ammo())
	assert_eq(seen, ["seed", "resin", "spark", "pebble"])


func test_aim_slows_walk() -> void:
	await _load("nene")
	Input.action_press("move_forward")
	await wait_seconds(0.5)
	var run := _flat_speed()
	assert_almost_eq(run, 5.5, 0.3, "running before aiming")
	Input.action_press("aim")
	await wait_seconds(0.4)
	assert_true(level.hero.is_aiming())
	assert_true(level.follow_cam.aim, "the camera follows aim mode")
	assert_almost_eq(_flat_speed(), run * Hero.AIM_SPEED_MULT, 0.3, "half speed while aiming")
	Input.action_release("aim")
	await wait_physics_frames(2)
	assert_false(level.hero.is_aiming())


func test_heavy_costs_20_stamina() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	assert_eq(level.hero.vitals.stamina, Vitals.STAMINA_MAX)
	kit.heavy()
	assert_almost_eq(level.hero.vitals.stamina, Vitals.STAMINA_MAX - 20.0, 0.001)
	assert_eq(kit.last_move(), "spin")
	assert_true(kit.busy())
