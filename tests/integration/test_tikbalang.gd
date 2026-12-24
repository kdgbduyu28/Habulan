extends GutTest
## The Tikbalang: his rules (TikbalangBrain), and the fight in 3-B: false shapes, standing stones,
## each hero's edge, and an arena put back in order when he falls.

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen["pre_boss_3"] = true


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _fight() -> Tikbalang:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("3-B", "nene")
	level.hero.invulnerable = true
	level.hero.global_position = level.layout.world_pos(12, 11) + Vector3.UP * 0.1
	return level._enemies.get_node("tikbalang") as Tikbalang


func _hit(source: String, damage := 10) -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.damage = damage
	return h


func test_brain() -> void:
	assert_eq(TikbalangBrain.phase_for(100, 100), 1)
	assert_eq(TikbalangBrain.phase_for(60, 100), 2)
	assert_eq(TikbalangBrain.phase_for(30, 100), 3)
	assert_eq(TikbalangBrain.decide(1, "prowl", 2.0, 2.0, 1, false, false, false), "wind_kick", "close: he kicks")
	assert_eq(TikbalangBrain.decide(1, "prowl", 2.0, 8.0, 1, false, false, false), "fade")
	assert_eq(TikbalangBrain.decide(2, "prowl", 0.0, 8.0, 1, false, false, false), "howl", "a new phase opens with a howl")
	assert_eq(TikbalangBrain.decide(1, "charge", 0.3, 8.0, 1, false, true, false), "stagger")
	assert_eq(TikbalangBrain.decide(1, "charge", 0.9, 8.0, 1, true, false, false), "recover")
	assert_eq(TikbalangBrain.decide(3, "charge", 0.9, 8.0, 3, true, false, false), "turn", "phase 3 comes back")
	assert_eq(TikbalangBrain.decide(3, "charge", 0.9, 8.0, 3, true, false, true), "recover", "but only once")
	assert_eq(TikbalangBrain.lanes(3, 2.0), [0.0, 2.0, -2.0, 4.0] as Array[float])
	assert_true(TikbalangBrain.interrupts("wind_charge", "shot"))
	assert_false(TikbalangBrain.interrupts("wind_charge", "card"))


func test_false_shapes_line_up_and_reveal_clears_them() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	t.force_state("wind_charge")
	assert_eq(t.doubles.size(), 2)
	for d in t.doubles:
		assert_null(d.find_child("FloorShadow", true, false), "only he has a shadow")
	assert_not_null(t.find_child("FloorShadow", true, false))
	t.reveal(5.0)
	assert_eq(t.doubles.size(), 0)


func test_each_hero_can_open_him() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	t.force_state("wind_charge")
	t.take_hit(_hit("shot"))
	assert_eq(t.state(), "flinch", "Nene's pebble breaks the tell")
	t.force_state("kick")
	t.on_timed_block()
	assert_eq(t.state(), "stagger", "Totoy's timed block turns the kick")


func test_a_standing_stone_stuns_him() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	var stone := get_tree().get_nodes_in_group("standing_stone")[0] as StandingStone
	t.force_state("wind_charge")
	var way := Vector3(stone.global_position.x - t.home.x, 0, stone.global_position.z - t.home.z).normalized()
	t.global_position = t.home
	t._lane_from = t.home
	t._lane_dir = way
	t._lane_len = 9.0
	t.force_state("charge")
	for i in 90:
		await wait_physics_frames(1)
		if t.state() == "stagger":
			break
	assert_eq(t.state(), "stagger")


func test_phase_two_breaks_the_rim_and_his_fall_mends_it() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	var rim := get_tree().get_nodes_in_group("crumble").filter(func(c): return (c as CrumbleSlab).boss)
	var wind := get_tree().get_nodes_in_group("wind")[0] as WindZone
	assert_eq(rim.size(), 2)
	assert_true(wind.dormant)
	t.hp = int(t.max_hp * 0.6)
	t.force_state("prowl")
	await wait_physics_frames(roundi(CrumbleSlab.SHAKE * 60.0) + 12)
	assert_eq(t.phase, 2)
	assert_false(wind.dormant, "the wind wakes")
	for c in rim:
		assert_eq((c as CrumbleSlab).phase, CrumbleSlab.DOWN)
	t.die()
	assert_true(wind.dormant)
	for c in rim:
		assert_eq((c as CrumbleSlab).phase, CrumbleSlab.SOLID)
	await wait_seconds(0.8)
	var level := get_tree().get_first_node_in_group("level") as Level
	assert_false(level.boss_rewards_held(), "the hook, the heart and the exit appear")
