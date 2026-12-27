extends GutTest
## World 5's own pieces in a small room: sluice and flood, echo bells, mirrors, ferry, echo door,
## the Echo Bell's ring, and its enemies.

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


## A 13 x 9 room, one step up, with a pool from column 6 to 8 right across it.
func _room(markers: Array, links := []) -> Level:
	var grid := ["#############"]
	for i in 7:
		grid.append("#^^^^^~~~^^^#")
	grid.append("#############")
	var data := {"id": "w5-test", "name": "t", "cell": 2.0, "kill_y": -10.0, "theme": "village", "seed": 1, "extras_required": false,
			"legend": {"#": {"piece": "wall"}, "^": {"piece": "floor", "h": 1}, "~": {"piece": "water"}}, "grid": grid, "links": links,
			"markers": [{"id": "s", "type": "start", "at": [2, 5]}, {"id": "e", "type": "exit", "at": [5, 1]},
					{"id": "hh", "type": "hint", "kind": "glow", "at": [4, 4]}] + markers}
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_data(data, "nene")
	return level


func _obj(level: Level, id: String) -> Node:
	return level.world.get_node("Objects/" + id)


func _foe(level: Level, id: String) -> Enemy:
	return level._enemies.get_node(id) as Enemy


func _put(level: Level, c: int, r: int) -> void:
	level.hero.global_position = level.layout.world_pos(c, r) + Vector3.UP * 0.1
	level.hero.velocity = Vector3.ZERO


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _hit(source: String, damage := 10, element := "") -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.damage = damage
	h.team = "hero"
	h.element = element
	return h


func test_sluice_drains_the_flood() -> void:
	var cells := []
	for y in range(1, 8):
		for x in range(6, 9):
			cells.append([x, y])
	var level := _room([{"id": "v", "type": "sluice", "at": [3, 3]}, {"id": "f", "type": "flood", "at": [6, 1], "cells": cells, "h": 0}], [["v", "f"]])
	await wait_physics_frames(3)
	var f := _obj(level, "f") as Flood
	assert_false(f.is_drained())
	(_obj(level, "v") as Sluice).interact(level.hero)
	await wait_physics_frames(roundi((Sluice.TURN_TIME + Flood.DRAIN_TIME) * 60.0) + 20)
	assert_true(f.is_drained())
	_put(level, 7, 4)
	await wait_physics_frames(40)
	assert_lt(_flat_dist(level.hero.global_position, level.layout.world_pos(7, 4)), 0.5, "the hero stands on the old street")
	assert_almost_eq(level.hero.global_position.y, 0.0, 0.2)


func test_solver_waits_for_the_sluice() -> void:
	var l := LevelLayout.parse(Db.level("5-1"))
	var p: Dictionary = Db.hero_def("totoy").puzzle
	assert_true((PuzzleSolver.solve(l, p).reached as Dictionary).has(LayoutValidator.cell_of(l.marker("exit"))))
	var dry := l.data.duplicate(true) as Dictionary
	dry.links = (dry.links as Array).filter(func(k): return str(k[0]) != "sluice_a")
	dry.links.append(["exit", "street_a"])
	assert_false((PuzzleSolver.solve(LevelLayout.parse(dry), p).reached as Dictionary).has(LayoutValidator.cell_of(l.marker("exit"))), "no way round the water")


func test_bells_ring_in_order_and_a_wrong_one_resets() -> void:
	var level := _room([{"id": "b1", "type": "echo_bell", "group": "g", "order": 1, "at": [2, 2]}, {"id": "b2", "type": "echo_bell", "group": "g", "order": 2, "at": [4, 2]},
			{"id": "b3", "type": "echo_bell", "group": "g", "order": 3, "at": [4, 6]}, {"id": "gt", "type": "gate", "at": [9, 4], "mode": "all"}], [["b1", "gt"], ["b2", "gt"], ["b3", "gt"]])
	await wait_physics_frames(3)
	var b: Array[EchoBellPost] = []
	for i in 3:
		b.append(_obj(level, "b%d" % (i + 1)) as EchoBellPost)
	b[0].ring()
	b[2].ring()
	assert_false(b[0].is_active(), "out of turn: all go quiet")
	b[0].interact(level.hero)
	b[1].take_hit(_hit("shot"))
	assert_true(b[1].is_active(), "a pebble rings one too")
	b[2].ring()
	assert_true(b.all(func(x: EchoBellPost) -> bool: return x.is_active()))
	b[0].ring()
	assert_true(b[0].is_active(), "done stays done")


func test_the_first_bell_shows_the_order() -> void:
	var level := _room([{"id": "b1", "type": "echo_bell", "group": "g", "order": 1, "at": [3, 4]}, {"id": "b2", "type": "echo_bell", "group": "g", "order": 2, "at": [4, 2]}])
	await wait_physics_frames(roundi(EchoBellPost.STEP * 60.0) + 12)
	assert_true((_obj(level, "b1") as EchoBellPost)._ring.visible, "seen, not only heard")


func test_mirrors_go_both_ways() -> void:
	var level := _room([{"id": "m1", "type": "mirror", "at": [2, 1], "to": "m2", "sign": 0}, {"id": "m2", "type": "mirror", "at": [10, 6], "to": "m1", "sign": 0, "facing": 180}])
	await wait_physics_frames(3)
	var a := _obj(level, "m1") as MirrorGate
	assert_true(a.open_to_hero(), "no sources: clear from the start")
	a.interact(level.hero)
	await wait_physics_frames(90)
	assert_lt(_flat_dist(level.hero.global_position, level.layout.world_pos(10, 6)), 2.6)
	(_obj(level, "m2") as MirrorGate).interact(level.hero)
	await wait_physics_frames(90)
	assert_lt(_flat_dist(level.hero.global_position, level.layout.world_pos(2, 1)), 2.6)


func test_ferry_carries_and_comes_back() -> void:
	var level := _room([{"id": "f", "type": "ferry", "at": [5, 4], "to": [9, 4]}])
	await wait_physics_frames(3)
	var f := _obj(level, "f") as Ferry
	_put(level, 5, 4)
	await wait_physics_frames(3)
	f.use(level.hero, false)
	assert_eq(level.hero.state, Hero.State.RIDE)
	await wait_physics_frames(110)
	assert_lt(_flat_dist(level.hero.global_position, level.layout.world_pos(9, 4)), 0.8)
	assert_eq(f.prompt_at(true), "Ride the ferry")
	assert_eq(f.prompt_at(false), "Call the ferry")
	f.use(level.hero, true)
	await wait_physics_frames(110)
	assert_lt(_flat_dist(level.hero.global_position, level.layout.world_pos(5, 4)), 0.8)


func test_a_broken_ferry_waits_for_its_parts() -> void:
	var level := _room([{"id": "t", "type": "tool", "look": "rope", "at": [2, 2]}, {"id": "f", "type": "ferry", "at": [5, 4], "to": [9, 4], "needs": "It wants a rope"}], [["t", "f"]])
	await wait_physics_frames(3)
	var f := _obj(level, "f") as Ferry
	assert_eq(f.prompt_at(false), "It wants a rope")
	f.use(level.hero, false)
	assert_ne(level.hero.state, Hero.State.RIDE)


func test_echo_door_needs_the_reward() -> void:
	var level := _room([{"id": "d", "type": "echo_door", "at": [2, 1], "to": [10, 6], "facing": 0, "to_facing": 0}])
	await wait_physics_frames(3)
	var d := _obj(level, "d") as EchoDoor
	assert_false(d.open_to_hero())
	Game.save.upgrades[EchoDoor.ITEM] = true
	assert_true(d.open_to_hero())
	d.interact(level.hero)
	await wait_physics_frames(130)
	assert_lt(_flat_dist(level.hero.global_position, level.layout.world_pos(10, 6)), 2.6)


func test_echo_door_is_only_a_way_with_the_item() -> void:
	for id in ["5-1", "5-2", "5-3", "5-4"]:
		var l := LevelLayout.parse(Db.level(id))
		var to := LayoutValidator.to_cell(l.marker("door"))
		var p: Dictionary = Db.hero_def("totoy").puzzle
		assert_false((PuzzleSolver.solve(l, p).reached as Dictionary).has(to), id)
		assert_true((PuzzleSolver.solve(l, p, {"items": {EchoDoor.ITEM: true}}).reached as Dictionary).has(to), id)


func test_the_lantern_rings_and_stuns_spirits() -> void:
	var level := _room([{"id": "w", "type": "enemy", "kind": "bell_wraith", "at": [4, 5]}, {"id": "h", "type": "enemy", "kind": "drowned_husk", "at": [2, 7]}])
	await wait_physics_frames(3)
	Game.save.upgrades[EchoPulse.ITEM] = true
	EchoPulse.ring_out(level.world, level.hero.global_position)
	await wait_physics_frames(roundi(EchoPulse.TIME * 60.0) + 8)
	assert_eq(_foe(level, "w").state(), "stagger")
	assert_ne(_foe(level, "h").state(), "stagger", "the drowned don't mind bells")


func test_shade_thins_out_and_light_holds_it() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "mist_shade", "at": [4, 2]}])
	await wait_physics_frames(3)
	var e := _foe(level, "g") as MistShade
	e.force_state("fade")
	var hp := e.hp
	e.take_hit(_hit("melee"))
	assert_eq(hp - e.hp, 5, "thin mist takes half")
	assert_true(e._figure.visible, "and stays in sight")
	assert_true(e.is_in_group("lockable"))
	e.take_hit(_hit("shot", 10, "spark"))
	assert_eq(e.state(), "form")
	assert_true(e.held_by_light())


func test_husk_rises_and_sparks_bite() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "drowned_husk", "at": [10, 7]}])
	await wait_physics_frames(3)
	var e := _foe(level, "g") as DrownedHusk
	assert_true(e.is_hidden())
	assert_false(e.is_in_group("lockable"))
	e.force_state("chase")
	assert_true(e.is_in_group("lockable"))
	var hp := e.hp
	e.take_hit(_hit("shot", 10, "spark"))
	assert_eq(hp - e.hp, 20)


func test_a_toll_slows_the_hero() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "bell_wraith", "at": [4, 5]}])
	await wait_physics_frames(3)
	var e := _foe(level, "g") as BellWraith
	assert_true(e.next_is_toll(), "the first cast is a ring on the floor")
	e._cast_orb()
	assert_not_null(e.last_toll)
	await wait_physics_frames(35)
	assert_true(e.last_toll.holds(level.hero.global_position))
	e.force_state("windup")
	e.take_hit(_hit("shot", 5))
	assert_eq(e.state(), "stagger", "a pebble stops the toll")


func test_mirror_double_copies_the_last_blow() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "mirror_double", "at": [10, 7]}])
	await wait_physics_frames(3)
	var e := _foe(level, "g") as MirrorDouble
	assert_eq(e.copy, "sling", "it starts as whoever looks at it")
	e.take_hit(_hit("melee", 1))
	assert_eq(e.copy, "rush")
	e.on_timed_block()
	var hp := e.hp
	e.take_hit(_hit("melee", 10))
	assert_eq(hp - e.hp, 15, "cracked glass")


func test_the_keepers_lamp_goes_out() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "crypt_keeper", "at": [4, 2]}])
	await wait_physics_frames(3)
	var e := _foe(level, "g") as CryptKeeper
	e.force_state("lamp")
	assert_eq(get_tree().get_nodes_in_group("ground_mark").size(), 3)
	e.take_hit(_hit("shot", 5))
	assert_eq(e.state(), "stagger")
	await wait_physics_frames(2)
	assert_eq(get_tree().get_nodes_in_group("ground_mark").size(), 0)
	e.force_state("attack")
	e.on_timed_block()
	assert_eq(e.state(), "stagger")
