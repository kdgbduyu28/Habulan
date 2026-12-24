extends GutTest
## World 4's own pieces in a small room: fire vents, thorn walls, firefly lamps, root bridges, smoke,
## the Root Sigil, lost woodcutters and its four enemies.

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


## A 13 x 9 room with a pit from column 6 to 8 across its middle rows.
func _room(markers: Array, links := []) -> Level:
	var grid := ["#############", "#...........#", "#.....#.....#", "#...........#", "#.....   ...#", "#.....   ...#", "#.....   ...#", "#...........#", "#############"]
	var data := {"id": "w4-test", "name": "t", "cell": 2.0, "kill_y": -10.0, "theme": "kapre_wood", "seed": 1, "extras_required": false,
			"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}, " ": null}, "grid": grid, "links": links,
			"markers": [{"id": "s", "type": "start", "at": [2, 5]}, {"id": "e", "type": "exit", "at": [11, 1]}] + markers}
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_data(data, "nene")
	return level


func _obj(level: Level, id: String) -> Node:
	return level.world.get_node("Objects/" + id)


func _hit(source := "melee", heavy := false, element := "") -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.team = "hero"
	h.heavy = heavy
	h.element = element
	h.damage = 10
	return h


func _foe(level: Level, kind: String, at := Vector2i(3, 3)) -> Enemy:
	var e := level.spawn_enemy(kind, level.layout.world_pos(at.x, at.y) + Vector3.UP * 0.1)
	level.hero.invulnerable = true
	return e


func _solid_at(level: Level, col: int, row: int) -> bool:
	var from := level.layout.world_pos(col, row) + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1)
	return not level.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func test_vent_warns_burns_and_goes_out() -> void:
	assert_eq(FireVent.phase_at(1.0, 2.0, 1.5), "cold")
	assert_eq(FireVent.phase_at(2.5, 2.0, 1.5), "warn", "it always warns first")
	assert_eq(FireVent.phase_at(3.5, 2.0, 1.5), "burn")
	var level := _room([{"id": "v", "type": "fire_vent", "at": [4, 5], "cells": [[4, 5], [4, 6]], "off": 1.6, "on": 1.0, "shift": 2.8}])
	await wait_physics_frames(3)
	var v := _obj(level, "v") as FireVent
	assert_eq(v.phase(), "burn")
	var hp := level.hero.vitals.quarters
	level.hero.global_position = level.layout.world_pos(4, 6) + Vector3.UP * 0.1
	await wait_physics_frames(6)
	assert_lt(level.hero.vitals.quarters, hp, "it burns")
	v.take_hit(_hit())
	v.take_hit(_hit())
	assert_false(v.is_active())
	v.take_hit(_hit())
	assert_true(v.is_active(), "three blows put it out")
	assert_false(v.burns_at(v.global_position))


func test_thorns_give_way_to_everyone() -> void:
	var marks := []
	for i in 3:
		marks.append({"id": "t%d" % i, "type": "thorn_wall", "at": [3 + 2 * i, 3]})
	var level := _room(marks)
	await wait_physics_frames(2)
	var plain := _obj(level, "t0") as ThornWall
	for i in ThornWall.HITS:
		assert_false(plain.is_active())
		plain.take_hit(_hit())
	assert_true(plain.is_active())
	var burnt := _obj(level, "t1") as ThornWall
	burnt.take_hit(_hit("shot", false, "spark"))
	assert_true(burnt.is_active(), "a spark is enough")
	var heavy := _obj(level, "t2") as ThornWall
	heavy.take_hit(_hit("melee", true))
	heavy.take_hit(_hit("melee", true))
	assert_true(heavy.is_active())


func test_lamp_wakes_and_grows_the_bridge() -> void:
	var level := _room([{"id": "l", "type": "firefly_lamp", "at": [4, 3], "path": [[5, 5]]},
			{"id": "br", "type": "root_bridge", "at": [6, 5], "cells": [[6, 5], [7, 5], [8, 5]], "dir": "e", "h": 0}], [["l", "br"]])
	level.hero.global_position = level.layout.world_pos(2, 7) + Vector3.UP * 0.1
	await wait_physics_frames(3)
	var lamp := _obj(level, "l") as FireflyLamp
	var br := _obj(level, "br") as RootBridge
	assert_false(lamp.is_active())
	assert_false(_solid_at(level, 7, 5))
	level.hero.global_position = level.layout.world_pos(4, 4) + Vector3.UP * 0.1
	await wait_physics_frames(3)
	assert_true(lamp.is_active(), "standing by it is enough")
	assert_true(lamp.is_in_group("light_source"))
	await wait_physics_frames(roundi(br.grow_time() * 60.0) + 12)
	assert_true(br.is_open())
	for c in [6, 7, 8]:
		assert_true(_solid_at(level, c, 5), "root at %d" % c)


func test_reveal_clears_the_smoke() -> void:
	var level := _room([{"id": "k", "type": "smoke", "at": [3, 3], "cells": [[2, 3], [3, 3], [4, 3], [3, 4]]}])
	await wait_physics_frames(2)
	var k := _obj(level, "k") as SmokeBank
	assert_false(k.is_clear())
	k.reveal(3.0)
	assert_true(k.is_clear())
	k._process(4.0)
	assert_false(k.is_clear(), "and it drifts back")


func test_sigil_root_carries_both_ways() -> void:
	var level := _room([{"id": "r", "type": "sigil_root", "at": [4, 5], "to": [10, 5]}])
	await wait_physics_frames(2)
	var r := _obj(level, "r") as SigilRoot
	level.hero.global_position = level.layout.world_pos(4, 5) + Vector3.UP * 0.1
	await wait_physics_frames(4)
	assert_false(r.open_to_hero())
	r.carry(level.hero, true)
	assert_ne(level.hero.state, Hero.State.RIDE, "nothing without the sigil")
	Game.save.upgrades["root_sigil"] = true
	r.carry(level.hero, true)
	assert_eq(level.hero.state, Hero.State.RIDE)
	await wait_physics_frames(150)
	assert_almost_eq(level.hero.global_position.x, level.layout.world_pos(10, 5).x, 0.7)
	r.carry(level.hero, false)
	await wait_physics_frames(150)
	assert_almost_eq(level.hero.global_position.x, level.layout.world_pos(4, 5).x, 0.7)


func test_the_sigil_is_a_charm_slot() -> void:
	var before := Charms.slots(Game.save)
	Game.save.upgrades["root_sigil"] = true
	assert_eq(Charms.slots(Game.save), before + 1)


func test_lost_folk_follow_home() -> void:
	var level := _room([{"id": "f", "type": "lost_folk", "at": [2, 1], "to": [10, 7], "name": "Totong"}])
	await wait_physics_frames(2)
	var f := _obj(level, "f") as LostFolk
	f.follow()
	assert_eq(f.state(), "following")
	level.hero.global_position = level.layout.world_pos(3, 3) + Vector3.UP * 0.1
	await wait_physics_frames(60)
	assert_lt(f.global_position.distance_to(level.hero.global_position), 3.0, "right behind")
	level.hero.global_position = level.layout.world_pos(9, 7) + Vector3.UP * 0.1
	for i in 300:
		await wait_physics_frames(1)
		if f.state() == "home":
			break
	assert_eq(f.state(), "home")


func test_mask_splits_once() -> void:
	var level := _room([])
	var m := _foe(level, "bark_mask") as BarkMask
	await wait_physics_frames(2)
	var h := _hit()
	h.damage = m.max_hp / 2 + 1
	m.take_hit(h)
	assert_true(m.split)
	var masks := level._enemies.get_children().filter(func(e): return e is BarkMask)
	assert_eq(masks.size(), 2)
	for x in masks:
		(x as Enemy).take_hit(_hit())
	assert_eq(level._enemies.get_children().filter(func(e): return e is BarkMask).size(), 2, "halves don't split")


func test_crawler_thorns_wither_with_it() -> void:
	var level := _room([])
	var c := _foe(level, "thorn_crawler") as ThornCrawler
	await wait_physics_frames(2)
	for i in ThornCrawler.MAX_PATCHES + 2:
		c.plant()
	assert_eq(get_tree().get_nodes_in_group("ground_patch").size(), ThornCrawler.MAX_PATCHES)
	c.die()
	await wait_physics_frames(35)
	assert_eq(get_tree().get_nodes_in_group("ground_patch").size(), 0)


func test_ember_is_put_out_and_catches_again() -> void:
	var level := _room([])
	var e := _foe(level, "ember_sprite") as EmberSprite
	await wait_physics_frames(2)
	e.take_hit(_hit())
	assert_true(e.is_doused())
	await wait_physics_frames(roundi(EmberSprite.DOUSE_TIME * 60.0) + 5)
	assert_false(e.is_doused())
	e.take_hit(_hit())
	assert_false(e.is_doused(), "freshly lit, it holds")


func test_guardian_knots() -> void:
	assert_eq(RootGuardian.damage_mult(false, 1.0), RootGuardian.BARK)
	assert_eq(RootGuardian.damage_mult(true, 1.0), 1.0, "the open chest")
	assert_eq(RootGuardian.damage_mult(false, -1.0), 1.0, "the back, always")
	var level := _room([])
	var g := _foe(level, "root_guardian") as RootGuardian
	await wait_physics_frames(2)
	assert_false(g.chest_open())
	g.reveal(3.0)
	assert_true(g.chest_open(), "Teks opens it")
	g.force_state("windup")
	assert_eq(g.cracks.size(), RootGuardian.LINE, "the ground cracks before the roots come")
	g.force_state("attack")
	g.on_timed_block()
	assert_eq(g.state(), "stagger", "Totoy turns the slam")


func test_the_keeper_calls_two_masks() -> void:
	var level := _room([])
	var g := _foe(level, "root_guardian") as RootGuardian
	g.configure({"rest": true})
	await wait_physics_frames(2)
	assert_eq(g.max_hp, RootGuardian.REST_HP)
	g.hp = g.max_hp / 2
	g.force_state("chase")
	await wait_physics_frames(2)
	assert_true(g.called)
	assert_eq(level._enemies.get_children().filter(func(e): return e is BarkMask).size(), 2)
