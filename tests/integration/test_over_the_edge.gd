extends GutTest
## An enemy that goes over an edge never falls for ever: an ordinary one is beaten, a guardian or a
## boss is back at its post.

var level: Level


func before_each() -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", "nene")
	level.hero.invulnerable = true
	await wait_physics_frames(3)


func _spawn(kind: String, elite := false) -> Enemy:
	var e := level.spawn_enemy(kind, level.hero.global_position + Vector3(2, 0.1, 0))
	if elite:
		e.mark_elite()
	await wait_physics_frames(3)
	return e


func test_an_ordinary_enemy_is_beaten() -> void:
	var e := await _spawn("forest_imp")
	watch_signals(e)
	e.global_position.y -= 20.0
	await wait_physics_frames(3)
	assert_false(is_instance_valid(e) and e.is_alive())


func test_a_guardian_climbs_back_hurt() -> void:
	var e := await _spawn("root_husk", true)
	var at := e.global_position
	e.global_position.y -= 20.0
	await wait_physics_frames(3)
	assert_true(e.is_alive())
	assert_almost_eq(e.global_position.y, at.y, 0.6)
	assert_lt(e.hp, e.max_hp)
	e.hp = 1
	e.global_position.y -= 20.0
	await wait_physics_frames(3)
	assert_true(e.is_alive(), "a fall alone never beats it")


func test_the_charger_of_3_2_stays_in_the_fight() -> void:
	var real := Game.save
	Game.save = SaveGame.new()
	for id: String in Db.dialogue():
		Game.save.seen[id] = true  # an opening scene would pause the level
	var lv := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(lv)
	lv.load_level("3-2", "nene")
	lv.hero.invulnerable = true
	var c: Enemy = lv._elites[0]
	lv.hero.global_position = c.global_position + Vector3(4, 0.1, 0)  # enemies far from the hero sleep
	await wait_physics_frames(3)
	c.global_position.y -= 60.0
	await wait_physics_frames(3)
	assert_gt(c.global_position.y, -2.0)
	Game.save = real
