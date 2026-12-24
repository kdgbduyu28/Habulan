extends GutTest
## The Kapre: his rules (KapreBrain), and the fight in 4-B: knots, smoke with its clear lane, the
## branch and the sweep, each hero's edge, and an arena put back in order when anyone falls.

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen["pre_boss_4"] = true


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _fight() -> Kapre:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("4-B", "nene")
	level.hero.invulnerable = true
	level.hero.global_position = level.layout.world_pos(12, 12) + Vector3.UP * 0.1
	return level._enemies.get_node("kapre") as Kapre


func _hit(source: String, damage := 10) -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.damage = damage
	return h


func test_brain() -> void:
	assert_eq(KapreBrain.phase_for(100, 100), 1)
	assert_eq(KapreBrain.phase_for(60, 100), 2)
	assert_eq(KapreBrain.phase_for(30, 100), 3)
	assert_eq(KapreBrain.decide(1, "stalk", 2.0, 5.0, 1, "stomp", false), "wind_stomp")
	assert_eq(KapreBrain.decide(2, "stalk", 0.0, 5.0, 1, "stomp", false), "roar", "a new phase opens with a roar")
	assert_eq(KapreBrain.decide(1, "stomp", 0.5, 5.0, 1, "stomp", false), "recover")
	assert_eq(KapreBrain.decide(1, "stomp", 0.5, 5.0, 1, "stomp2", true), "wind_stomp", "the double")
	assert_eq(KapreBrain.decide(1, "stomp", 0.5, 5.0, 1, "stomp2", false), "recover", "but only a double")
	assert_eq(KapreBrain.decide(3, "sweep", 0.6, 5.0, 3, "sweep", true), "wind_sweep", "there and back")
	for p in [1, 2, 3]:
		for plan in KapreBrain.PLANS[p - 1]:
			assert_true(KapreBrain.TELLS.has(KapreBrain.act_of(plan)), "every plan has a tell")
	assert_false(KapreBrain.PLANS[0].has("smoke") or KapreBrain.PLANS[0].has("branch"))
	assert_false(KapreBrain.PLANS[1].has("sweep"), "the sweep is kept for the end")
	assert_lt(KapreBrain.damage_mult("stalk", 1), 1.0, "knots shield him")
	assert_gt(KapreBrain.damage_mult("stagger", 0), 1.0)


func test_sweep_reach() -> void:
	assert_true(Kapre.sweep_reaches(Vector3(0, 0, -3), Vector3.FORWARD))
	assert_false(Kapre.sweep_reaches(Vector3(0, 0, -7), Vector3.FORWARD), "step back")
	assert_false(Kapre.sweep_reaches(Vector3(0, 0, 3), Vector3.FORWARD), "or get behind him")


func test_phase_two_knots_shield_until_broken() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	k.hp = int(k.max_hp * 0.6)
	k.force_state("stalk")
	await wait_physics_frames(3)
	assert_eq(k.state(), "roar")
	assert_eq(k.live_knots(), Kapre.KNOTS)
	var level := get_tree().get_first_node_in_group("level") as Level
	for n in k.knots:
		assert_true(level.layout.is_walkable(int(n.global_position.x / 2.0), int(n.global_position.z / 2.0)), "a knot anyone can reach")
	var hp := k.hp
	k.take_hit(_hit("melee", 100))
	assert_eq(hp - k.hp, 35)
	var first := k.knots[0]
	for i in RootKnot.HITS:
		assert_false(first.is_broken())
		first.take_hit(_hit("melee"))
	assert_true(first.is_broken(), "anyone breaks one")
	k.knots[1].take_hit(_hit("shot"))
	assert_eq(k.live_knots(), 1, "a pebble breaks one at once")
	k.knots[2].take_hit(_hit("shot"))
	assert_eq(k.state(), "stagger", "the last one brings him down")


func test_smoke_has_a_clear_lane() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	k.force_state("smoke")
	assert_true(k.smoke_on())
	var s := k.smoke
	assert_false(s.covers(s.global_position + s.lane_dir * 5.0), "the lane is clear")
	assert_true(s.covers(s.global_position + s.lane_dir.cross(Vector3.UP) * 5.0))
	k.reveal(5.0)
	assert_false(k.smoke_on(), "Teks blows it off")
	assert_eq(k.state(), "flinch")


func test_each_hero_can_open_him() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	k.force_state("wind_smoke")
	k.take_hit(_hit("shot"))
	assert_eq(k.state(), "flinch", "Nene's pebble at the roll")
	for st in ["branch", "sweep"]:
		k.force_state(st)
		k.on_timed_block()
		assert_eq(k.state(), "stagger", "Totoy turns the %s" % st)


func test_the_branch_lands_where_its_shadow_stopped() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	k.force_state("wind_branch")
	var b := get_tree().get_first_node_in_group("falling_branch") as FallingBranch
	assert_not_null(b)
	await wait_physics_frames(roundi(FallingBranch.FOLLOW * 60.0) + 2)
	var at := b.global_position
	var hero := Hero.current(get_tree())
	hero.global_position += Vector3(4, 0, 0)
	await wait_physics_frames(roundi(FallingBranch.HOLD * 60.0) + 3)
	assert_true(b.has_landed())
	assert_almost_eq(b.global_position.x, at.x, 0.01, "walking away is enough")


func test_he_goes_through_every_phase_by_himself() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	var seen := {}
	Engine.time_scale = 6.0
	for p: float in [1.0, 0.6, 0.3]:
		k.hp = int(k.max_hp * p)
		for i in 260:
			await wait_physics_frames(1)
			seen[k.state()] = true
	Engine.time_scale = 1.0
	for st in ["stomp", "branch", "smoke", "sweep", "roar", "recover"]:
		assert_true(seen.has(st), "saw %s" % st)


func test_a_fallen_hero_clears_the_air() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	k.force_state("smoke")
	k.force_state("wind_branch")
	Hero.current(get_tree()).died.emit()
	assert_false(k.smoke_on())
	assert_eq(k.state(), "stalk")
	await wait_physics_frames(2)
	assert_eq(get_tree().get_nodes_in_group("falling_branch").size(), 0)


func test_beaten_he_stays_and_sits() -> void:
	var k := _fight()
	await wait_physics_frames(3)
	k.hp = int(k.max_hp * 0.3)
	k.force_state("roar")
	k.force_state("smoke")
	k.die()
	await wait_seconds(0.8)
	var level := get_tree().get_first_node_in_group("level") as Level
	assert_false(level.boss_rewards_held(), "the sigil, the heart and the exit appear")
	assert_eq(get_tree().get_nodes_in_group("root_knot").size(), 0)
	var rest := get_tree().get_first_node_in_group("kapre_rest") as KapreRest
	assert_not_null(rest, "he is freed, not killed")
	for i in 600:
		await wait_physics_frames(1)
		if rest.is_seated():
			break
	assert_true(rest.is_seated())
	for id in ["boss_heart", "sigil_gift", "exit"]:
		var c := LayoutValidator.cell_of(level.layout.marker(id))
		assert_gt(rest.global_position.distance_to(level.layout.world_pos(c.x, c.y)), 3.0, "clear of the %s" % id)
