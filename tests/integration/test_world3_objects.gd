extends GutTest
## World 3's own pieces in a small room: wind, swing bridge, crumbling slabs, fog, the Wind Hook,
## bells and its four enemies.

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
	var data := {"id": "w3-test", "name": "t", "cell": 2.0, "kill_y": -10.0, "theme": "mountain", "seed": 1, "extras_required": false,
			"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}, " ": null}, "grid": grid, "links": links,
			"markers": [{"id": "s", "type": "start", "at": [2, 5]}, {"id": "e", "type": "exit", "at": [11, 1]}] + markers}
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_data(data, "nene")
	return level


func _obj(level: Level, id: String) -> Node:
	return level.world.get_node("Objects/" + id)


func test_gust_timing() -> void:
	assert_eq(WindZone.strength_at(0.5, 2.0, 2.5), 0.0, "calm first")
	assert_gt(WindZone.shown_at(2.0, 2.0, 2.5), 0.0, "streaks show before it bites")
	assert_eq(WindZone.strength_at(2.0, 2.0, 2.5), 0.0)
	assert_eq(WindZone.strength_at(3.5, 2.0, 2.5), 1.0)
	assert_eq(WindZone.strength_at(9.0, 2.0, 0.0), 1.0, "no lull: steady")


func test_wind_pushes_and_rocks_shelter() -> void:
	var cells := []
	for y in range(1, 8):
		for x in range(1, 12):
			cells.append([x, y])
	var level := _room([{"id": "w", "type": "wind", "at": [2, 1], "cells": cells, "dir": "s", "speed": 3.5, "off": 0.0}])
	await wait_physics_frames(3)
	var z := level.hero.global_position.z
	await wait_physics_frames(30)
	assert_gt(level.hero.global_position.z, z + 0.8, "pushed south")
	level.hero.global_position = level.layout.world_pos(6, 3) + Vector3(0, 0.1, -0.6)  # south of the rock at (6, 2)
	level.hero.velocity = Vector3.ZERO
	await wait_physics_frames(3)
	assert_true((_obj(level, "w") as WindZone).sheltered(level.hero))
	var z2 := level.hero.global_position.z
	await wait_physics_frames(20)
	assert_almost_eq(level.hero.global_position.z, z2, 0.15, "the rock holds the wind off")


func test_bell_swings_the_bridge() -> void:
	var level := _room([{"id": "b", "type": "switch", "style": "bell", "at": [3, 3]},
			{"id": "br", "type": "swing_bridge", "at": [6, 5], "cells": [[6, 5], [7, 5], [8, 5]], "dir": "e", "h": 0}], [["b", "br"]])
	await wait_physics_frames(2)
	var br := _obj(level, "br") as SwingBridge
	assert_false(br.is_open())
	var hit := HitInfo.new()
	hit.source = "melee"
	hit.team = "hero"
	(_obj(level, "b") as Switch).take_hit(hit)
	await wait_physics_frames(roundi(SwingBridge.TURN_TIME * 60.0) + 10)
	assert_true(br.is_open())
	var from := level.layout.world_pos(7, 5) + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1)
	assert_false(level.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "there is a deck to stand on")


func test_slab_falls_and_grows_back() -> void:
	var level := _room([{"id": "c", "type": "crumble", "at": [6, 5], "cells": [[6, 5]], "h": 0}])
	await wait_physics_frames(2)
	var c := _obj(level, "c") as CrumbleSlab
	level.hero.global_position = level.layout.world_pos(6, 5) + Vector3.UP * 0.1
	await wait_physics_frames(roundi((CrumbleSlab.HOLD + CrumbleSlab.SHAKE) * 60.0) + 25)
	assert_eq(c.phase, CrumbleSlab.DOWN)
	level.hero.global_position = level.layout.world_pos(2, 5) + Vector3.UP * 0.1
	await wait_physics_frames(roundi(CrumbleSlab.GONE * 60.0) + 10)
	assert_eq(c.phase, CrumbleSlab.SOLID)


func test_fog_closes_in_and_lifts() -> void:
	var level := _room([{"id": "f", "type": "fog_bank", "at": [2, 5], "cells": [[1, 5], [2, 5], [3, 5]], "near": 9.0}])
	await wait_physics_frames(120)
	var f := _obj(level, "f") as FogBank
	assert_eq(f.thickness(), 1.0)
	level.hero.global_position = level.layout.world_pos(10, 2) + Vector3.UP * 0.1
	await wait_physics_frames(120)
	assert_eq(f.thickness(), 0.0)


func test_hook_needs_the_reward_and_crosses_the_gap() -> void:
	var level := _room([{"id": "h", "type": "hook", "at": [5, 5], "to": [9, 5]}])
	await wait_physics_frames(2)
	var h := _obj(level, "h") as HookAnchor
	level.hero.global_position = level.layout.world_pos(5, 5) + Vector3.UP * 0.05
	assert_false(h.prompt_enabled())
	h.interact(level.hero)
	assert_ne(level.hero.state, Hero.State.RIDE)
	Game.save.upgrades[HookAnchor.ITEM] = true
	assert_true(h.prompt_enabled())
	h.interact(level.hero)
	await wait_physics_frames(75)
	var to := level.layout.world_pos(9, 5)
	assert_lt(Vector2(level.hero.global_position.x - to.x, level.hero.global_position.z - to.z).length(), 0.5)


func test_hook_is_only_a_way_for_the_solver_with_the_item() -> void:
	var l := LevelLayout.parse(Db.level("3-1"))
	var to := LayoutValidator.to_cell(l.marker("hook_ledge"))
	var p: Dictionary = Db.hero_def("totoy").puzzle
	assert_false((PuzzleSolver.solve(l, p).reached as Dictionary).has(to))
	assert_true((PuzzleSolver.solve(l, p, {"items": {HookAnchor.ITEM: true}}).reached as Dictionary).has(to))


func test_sentry_sleeps_until_struck() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "stone_sentry", "at": [10, 7]}])
	await wait_physics_frames(3)
	var e := level._enemies.get_node("g") as StoneSentry
	assert_true(e.is_asleep())
	assert_false(e.is_in_group("lockable"))
	var hit := HitInfo.new()
	hit.damage = 50
	e.take_hit(hit)
	assert_false(e.is_asleep())
	assert_eq(e.hp, e.max_hp, "the first blow only wakes it")
	assert_true(e.is_in_group("lockable"))
	e.force_state("attack")
	assert_not_null(e.last_ring)


func test_charger_rushes_twice() -> void:
	var def := Db.enemy("horned_charger")
	var t := TunnelBrute.CHARGE_TIME
	assert_eq(HornedCharger.charger_decide("attack", 5.0, t, def, true, false, false), "windup")
	assert_eq(HornedCharger.charger_decide("attack", 5.0, t, def, true, false, true), "recover")
	assert_eq(HornedCharger.charger_decide("attack", 5.0, 0.2, def, true, true, false), "stagger", "a wall ends it")


func test_wind_wisp_shoves() -> void:
	var level := _room([{"id": "g", "type": "enemy", "kind": "wind_wisp", "at": [10, 1]}])
	await wait_physics_frames(3)
	var e := level._enemies.get_node("g") as WindWisp
	var x := level.hero.global_position.x
	assert_not_null(e.burst(level.hero.global_position, Vector3.RIGHT))
	await wait_physics_frames(25)
	assert_gt(level.hero.global_position.x, x + 0.8)


## The pit is at columns 6-8; a wind to the east blows over rows 4-6 toward it.
func test_wind_cannot_blow_a_hero_who_stands_firm_off_an_edge() -> void:
	var cells := []
	for x in range(1, 9):
		for y in range(4, 7):
			cells.append([x, y])
	var level := _room([{"id": "w", "type": "wind", "at": [2, 5], "cells": cells, "dir": "e", "speed": 3.5, "off": 0.0}])
	await wait_physics_frames(6)
	var hero := level.hero
	hero.global_position = level.layout.world_pos(4, 5, 0.0) + Vector3.UP * 0.1
	var from := hero.global_position.x
	var hearts := hero.vitals.quarters
	await wait_physics_frames(90)
	assert_gt(hero.global_position.x, from + 1.0, "it still pushes")
	assert_true(hero.is_on_floor(), "but not over")
	assert_eq(hero.vitals.quarters, hearts)
	assert_gt(hero.blown_t, 0.0)
	assert_eq(hero._blown(Vector3.RIGHT), hero.wind, "somebody walking has no such hold")
	level._fall_out()
	assert_eq(hero.hurt_by_what, "wind")
	assert_ne(FallTips.tip(null, "nene", "wind"), "")
