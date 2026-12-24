extends GutTest
## The White Lady: her rules (LadyBrain), and the fight in 5-B: waves with gaps, false selves, bells,
## each hero's edge, stones that sink, and an arena put back in order.

var _real_save: SaveGame = null
var _level: Level = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen["pre_boss_5"] = true


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _fight() -> WhiteLady:
	_level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(_level)
	_level.load_level("5-B", "nene")
	_level.hero.invulnerable = true
	_level.hero.global_position = _level.layout.world_pos(12, 12) + Vector3.UP * 0.1
	return _level._enemies.get_node("multo") as WhiteLady


func _hit(source: String, damage := 10) -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.damage = damage
	h.team = "hero"
	return h


func test_brain() -> void:
	assert_eq(LadyBrain.phase_for(100, 100), 1)
	assert_eq(LadyBrain.phase_for(60, 100), 2)
	assert_eq(LadyBrain.phase_for(30, 100), 3)
	assert_eq(LadyBrain.decide(1, "drift", 2.0, 6.0, 1, "wave", false, false), "wind_wave")
	assert_eq(LadyBrain.decide(1, "drift", 2.0, 6.0, 1, "sweep", false, false), "come")
	assert_eq(LadyBrain.decide(1, "come", 0.2, 2.0, 1, "sweep", false, false), "wind_sweep")
	assert_eq(LadyBrain.decide(1, "come", 2.0, 9.0, 1, "sweep", false, false), "wind_sweep", "she doesn't chase for ever")
	assert_eq(LadyBrain.decide(2, "drift", 0.0, 6.0, 1, "wave", false, false), "summon", "phase 2 opens with the bells")
	assert_eq(LadyBrain.decide(3, "drift", 0.0, 6.0, 2, "wave", false, false), "sink", "phase 3 with the stones")
	assert_eq(LadyBrain.decide(1, "wave", 2.0, 6.0, 1, "wave", false, false), "recover")
	assert_eq(LadyBrain.decide(3, "wave", 2.0, 6.0, 3, "wave", false, false), "wind_wave", "a second wave")
	assert_eq(LadyBrain.decide(3, "wave", 2.0, 6.0, 3, "wave", false, true), "recover", "but only one more")
	assert_gt(LadyBrain.damage_mult("stagger", false), 1.0)
	assert_lt(LadyBrain.damage_mult("drift", true), 1.0)


func test_every_wave_leaves_gaps() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	for i in 6:
		t.force_state("wind_wave")
		var w := t.last_wave
		assert_eq(w.gaps.size(), 2)
		for g in w.gaps:
			assert_true(w.in_gap(g))
			assert_lt(absf(g), t.arena_radius - LakeWave.GAP * 0.5, "a gap over the island")
		t.force_state("recover")
		await wait_physics_frames(1)


func test_only_she_has_a_reflection_and_reveal_clears_the_rest() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	t.force_state("summon")
	assert_eq(t.doubles.size(), 2)
	for d in t.doubles:
		assert_null(d.find_child("Reflection", true, false))
	assert_not_null(t.find_child("Reflection", true, false))
	t.reveal(5.0)
	assert_eq(t.doubles.size(), 0)


func test_the_ward_and_its_bells() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	t.force_state("summon")
	assert_eq(t.bells.size(), 3)
	assert_true(t.warded())
	var hp := t.hp
	t.take_hit(_hit("melee", 100))
	assert_eq(hp - t.hp, 35, "it hurts her less, but it still counts")
	for b in t.bells.duplicate():
		(b as BellAnchor).take_hit(_hit("shot"))
	assert_false(t.warded())
	assert_eq(t.state(), "stagger")
	hp = t.hp
	t.take_hit(_hit("melee", 100))
	assert_eq(hp - t.hp, 150)


func test_a_timed_block_turns_the_sleeve() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	t.force_state("sweep")
	t.on_timed_block()
	assert_eq(t.state(), "stagger")


func test_stones_sink_and_come_back_when_she_rests() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	var stones := get_tree().get_nodes_in_group("sink_stone")
	assert_eq(stones.size(), 4)
	t.force_state("sink")
	await wait_physics_frames(roundi((SinkStone.WARN + CrumbleSlab.SHAKE) * 60.0) + 20)
	for s in stones:
		assert_eq((s as SinkStone).phase, CrumbleSlab.DOWN)
	t.die()
	for s in stones:
		assert_eq((s as SinkStone).phase, CrumbleSlab.SOLID)
	assert_eq(t.bells.size(), 0)
	await wait_seconds(0.8)


func test_the_arena_starts_over_with_the_hero() -> void:
	var t := _fight()
	await wait_physics_frames(3)
	t.force_state("summon")
	t.force_state("sink")
	assert_eq(t.handled_phase, 3)
	var hero := _level.hero
	var was := hero.state
	hero.state = Hero.State.DEAD
	t._physics_process(0.016)
	hero.state = was
	t._physics_process(0.016)
	assert_eq(t.handled_phase, 1)
	assert_eq(t.doubles.size(), 0)
	assert_false(t.warded())


func test_her_name_changes_the_last_scene() -> void:
	assert_true(Db.dialogue().has("after_multo"))
	assert_true(Db.dialogue().has("after_multo_named"))
	assert_ne(str(Db.dialogue().after_multo), str(Db.dialogue().after_multo_named))
