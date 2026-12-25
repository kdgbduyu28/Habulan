extends GutTest
## Hari ng Kadiliman: his rules (HariBrain), and the fight in 6-B: the veil and its three seal
## points, each hero's edge, and an arena put back in order when he or the hero falls.

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen["pre_boss_6"] = true


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _fight(hero := "nene") -> Hari:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("6-B", hero)
	level.hero.invulnerable = true
	level.hero.global_position = level.layout.world_pos(12, 11) + Vector3.UP * 0.1
	return level._enemies.get_node("hari") as Hari


func _hit(source: String, damage := 10, element := "") -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.damage = damage
	h.element = element
	return h


func _points() -> Array:
	return get_tree().get_nodes_in_group("seal_point")


func _patches() -> Array:
	return get_tree().get_nodes_in_group("corruption")


func test_brain() -> void:
	assert_eq(HariBrain.phase_for(100, 100), 1)
	assert_eq(HariBrain.phase_for(60, 100), 2)
	assert_eq(HariBrain.phase_for(30, 100), 3)
	assert_eq(HariBrain.decide(2, "stalk", 0.0, 8.0, 1, "rise", 0, true, 0), "corrupt", "phase 2 opens with the floor")
	assert_eq(HariBrain.decide(1, "stalk", 1.0, 2.0, 1, "cleave", 0, true, 0), "wind_cleave")
	assert_eq(HariBrain.decide(1, "stalk", 1.0, 8.0, 1, "cleave", 0, true, 0), "stalk", "too far to swing yet")
	assert_eq(HariBrain.decide(3, "dash", 1.0, 8.0, 2, "dash", 2, true, 0), "wind_dash", "the chain goes on")
	assert_eq(HariBrain.decide(3, "dash", 1.0, 8.0, 2, "dash", 0, false, 0), "recover", "and always ends in a rest")
	assert_gt(HariBrain.recover_for(3), HariBrain.recover_for(2))
	assert_eq(HariBrain.attack_at(1, 2, 1), "blades", "no more guards while one stands")
	for a in HariBrain.TELLS:
		for first in [true, false]:
			assert_gte(HariBrain.tell_for(a, 3, first), 0.45)


## Every phase brings something the one before did not have.
func test_each_phase_adds_something() -> void:
	assert_false((HariBrain.ATTACKS[1] as Array).has("rise"))
	assert_true((HariBrain.ATTACKS[2] as Array).has("rise"))
	assert_false((HariBrain.ATTACKS[2] as Array).has("dash"))
	assert_true((HariBrain.ATTACKS[3] as Array).has("dash"))


func test_seal_points_suit_a_hero_but_open_for_all() -> void:
	for hero in Db.HERO_IDS:
		for style in SealPoint.SUITS:
			assert_gt(SealPoint.work_for(style, hero, false), 0)
	assert_eq(SealPoint.work_for("brace", "totoy", false), SealPoint.SUITED)
	assert_eq(SealPoint.work_for("sigil", "nene", false), SealPoint.SUITED)
	assert_eq(SealPoint.work_for("order", "teks", false), SealPoint.SUITED)


func test_the_veil_holds_until_three_points_break() -> void:
	var h := _fight()
	await wait_physics_frames(3)
	h.hp = int(h.max_hp * 0.6)
	h.force_state("corrupt")
	assert_eq(h.points_left, 3)
	assert_true(h.is_veiled())
	assert_eq(_patches().filter(func(c): return (c as Corruption).is_spread()).size(), 4)
	var hp := h.hp
	h.take_hit(_hit("melee", 100))
	assert_eq(h.hp, hp - roundi(100 * HariBrain.VEIL_MULT))
	h.take_hit(_hit("melee", 99999))
	assert_true(h.is_alive(), "not before the veil is down")
	h.reveal(3.0)
	assert_false(h.is_veiled(), "a reveal thins it")
	for p: SealPoint in _points():
		assert_true(p.is_alive())
		for i in SealPoint.WORK:
			p._gap = 0.0
			p.take_hit(_hit("melee"))
	assert_eq(h.points_left, 0)
	assert_true(h.unveiled)
	assert_eq(h.state(), "fallen")
	assert_eq(_patches().filter(func(c): return (c as Corruption).is_spread()).size(), 0)


func test_each_hero_has_an_edge() -> void:
	var h := _fight()
	await wait_physics_frames(3)
	h.force_state("wind_blades")
	h.take_hit(_hit("shot"))
	assert_eq(h.state(), "flinch", "Nene spoils the blades")
	h.force_state("wind_rise")
	h.take_hit(_hit("spell", 10, "spark"))
	assert_eq(h.state(), "flinch", "Teks spoils the spikes")
	h.force_state("wind_dash")
	h.force_state("dash")
	h.on_timed_block()
	assert_eq(h.state(), "stagger", "Totoy turns the dash")


func test_he_calls_two_guards_and_throws_blades() -> void:
	var h := _fight()
	await wait_physics_frames(3)
	h.force_state("summon")
	assert_eq(h.living_guards(), Hari.GUARDS)
	h.force_state("wind_blades")
	h.force_state("blades")
	await wait_physics_frames(12)
	assert_gt(get_tree().get_nodes_in_group("shadow_blade").size(), 0)


func test_a_fallen_hero_finds_the_arena_as_it_was() -> void:
	var h := _fight()
	await wait_physics_frames(3)
	var level := get_tree().get_first_node_in_group("level") as Level
	h.force_state("summon")
	h.hp = int(h.max_hp * 0.6)
	h.force_state("corrupt")
	level.hero.state = Hero.State.DEAD
	await wait_physics_frames(2)
	assert_eq(h.living_guards(), 0)
	assert_eq(h.points_left, 0)
	assert_eq(_patches().filter(func(c): return (c as Corruption).is_spread()).size(), 0)
	assert_eq(h.handled_phase, 1, "phase 2 opens again")
	assert_lt(h.global_position.distance_to(h.home - h._off), 0.6)


func test_his_fall_mends_everything_and_gives_the_seal() -> void:
	var h := _fight()
	await wait_physics_frames(3)
	h.force_state("summon")
	h.force_state("corrupt")
	h.die()
	assert_eq(_points().filter(func(p): return (p as SealPoint).is_alive()).size(), 0)
	assert_eq(_patches().filter(func(c): return (c as Corruption).is_spread()).size(), 0)
	await wait_seconds(0.8)
	var level := get_tree().get_first_node_in_group("level") as Level
	assert_false(level.boss_rewards_held(), "the heart, the Dawn Seal and the exit appear")
