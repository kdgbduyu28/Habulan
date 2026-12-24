extends GutTest
## World 6's own pieces in a small room: lava, corruption, the six seals, a spirit's cage, the
## four enemies, the Dawn trials and the ending.

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


## A 15 x 13 room with a pit in its south-east corner.
func _room(markers: Array, links := [], hero := "nene") -> Level:
	var grid := ["###############"]
	for y in 11:
		grid.append("#.............#" if y < 7 else "#.........   .#")
	grid.append("###############")
	var data := {"id": "w6-test", "name": "t", "cell": 2.0, "kill_y": -10.0, "theme": "ash", "seed": 1, "extras_required": false,
			"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}, " ": null}, "grid": grid, "links": links,
			"markers": [{"id": "s", "type": "start", "at": [1, 11]}, {"id": "e", "type": "exit", "at": [13, 1]}] + markers}
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_data(data, hero)
	return level


func _obj(level: Level, id: String) -> Node:
	return level.world.get_node("Objects/" + id)


func _put(level: Level, col: int, row: int) -> void:
	level.hero.global_position = level.layout.world_pos(col, row) + Vector3.UP * 0.05
	level.hero.velocity = Vector3.ZERO


func _hit(source := "melee", damage := 10, from := Vector3.ZERO) -> HitInfo:
	var h := HitInfo.new()
	h.source = source
	h.damage = damage
	h.from_pos = from
	h.team = "hero"
	return h


func test_lava_is_a_fall() -> void:
	var cells := []
	for y in range(8, 12):
		for x in range(10, 13):
			cells.append([x, y])
	var level := _room([{"id": "v", "type": "lava", "at": [11, 9], "cells": cells, "h": 0}])
	await wait_physics_frames(20)
	var before := level.hero.vitals.quarters
	var safe := level.hero.last_safe
	level.hero.global_position = level.layout.world_pos(11, 9) + Vector3.DOWN * 0.7
	await wait_physics_frames(3)
	assert_lt(level.hero.vitals.quarters, before)
	assert_lt(level.hero.global_position.distance_to(safe), 1.0, "back on the last safe ground")


func _bad_ground() -> Dictionary:
	var cells := []
	for y in range(2, 7):
		for x in range(4, 10):
			cells.append([x, y])
	return {"id": "c", "type": "corruption", "at": [5, 5], "cells": cells, "heart": [7, 4]}


func test_corruption_bites_until_its_heart_breaks() -> void:
	Game.save.cleared["5-B"] = true
	QuestBook.accept(Game.save, "s_guides")
	var level := _room([_bad_ground(), {"id": "g", "type": "guide", "at": [12, 3]}], [["c", "g"]])
	await wait_physics_frames(2)
	var c := _obj(level, "c") as Corruption
	var g := _obj(level, "g") as SpiritGuide
	assert_false(g.prompt_enabled(), "the heart holds the cage shut")
	_put(level, 5, 5)
	var before := level.hero.vitals.quarters
	await wait_physics_frames(roundi(Corruption.BITE * 60.0) + 10)
	assert_lt(level.hero.vitals.quarters, before)
	for i in Corruption.HEART_HITS:
		c.take_hit(_hit())
		await wait_physics_frames(roundi(Corruption.HIT_GAP * 60.0) + 2)
	assert_true(c.is_active())
	before = level.hero.vitals.quarters
	await wait_physics_frames(roundi(Corruption.BITE * 60.0) + 40)
	assert_eq(level.hero.vitals.quarters, before, "the ground is good again")
	assert_true(g.prompt_enabled())
	g.interact(level.hero)
	assert_eq(int(QuestBook.state(Game.save, "s_guides").progress), 1)


func _seal(trial: String, more := {}) -> Array:
	var m := {"id": "q", "type": "seal", "at": [6, 6], "trial": trial}
	m.merge(more)
	var level := _room([m])
	level.hero.invulnerable = true
	_put(level, 6, 8)
	return [level, _obj(level, "q") as DarkSeal]


func test_seal_fight() -> void:
	var a := _seal("fight", {"foes": [["corrupted_imp"], ["corrupted_imp", "void_archer"]]})
	var level: Level = a[0]
	var s: DarkSeal = a[1]
	await wait_physics_frames(3)
	_put(level, 6, 8)
	s.interact(level.hero)
	for wave in 2:
		await wait_physics_frames(3)
		assert_false(s.is_active())
		for e in get_tree().get_nodes_in_group("enemies"):
			(e as Enemy).die()
	await wait_physics_frames(3)
	assert_true(s.is_active())


func test_seal_order_is_replayed_after_a_mistake() -> void:
	var a := _seal("order")
	var level: Level = a[0]
	var s: DarkSeal = a[1]
	await wait_physics_frames(3)
	s.interact(level.hero)
	s._t = 10.0
	await wait_physics_frames(2)
	level.hero.global_position = s._pieces[s.order[1]].global_position + Vector3.UP * 0.05
	await wait_physics_frames(2)
	assert_eq(s.done, 0, "the second stone first is wrong")
	_put(level, 6, 8)
	s._t = 10.0
	await wait_physics_frames(2)
	for i in s.order.duplicate():
		level.hero.global_position = s._pieces[i].global_position + Vector3.UP * 0.05
		await wait_physics_frames(2)
		if s.is_active():
			break
	assert_true(s.is_active())


func test_seal_hold_and_walking_away() -> void:
	var a := _seal("hold")
	var level: Level = a[0]
	var s: DarkSeal = a[1]
	await wait_physics_frames(3)
	_put(level, 6, 7)
	s.interact(level.hero)
	await wait_physics_frames(30)
	assert_gt(s._t, 0.3)
	_put(level, 13, 2)
	await wait_physics_frames(3)
	assert_false(s.running, "too far: it settles")
	assert_true(s.prompt_enabled())
	_put(level, 6, 7)
	s.interact(level.hero)
	s._t = DarkSeal.HOLD_TIME - 0.05
	await wait_physics_frames(8)
	assert_true(s.is_active())


func test_seal_motes_pulse_and_sweep() -> void:
	var a := _seal("motes")
	var level: Level = a[0]
	var s: DarkSeal = a[1]
	await wait_physics_frames(3)
	s.interact(level.hero)
	await wait_physics_frames(2)
	for i in DarkSeal.MOTES:
		level.hero.global_position = s._pieces[i].global_position
		await wait_physics_frames(2)
		if s.is_active():
			break
	assert_true(s.is_active(), "motes")
	level.queue_free()
	await wait_physics_frames(2)
	a = _seal("pulse")
	level = a[0]
	s = a[1]
	await wait_physics_frames(3)
	_put(level, 6, 8)
	s.interact(level.hero)
	s.take_hit(_hit())
	assert_eq(s.done, 0, "shut: nothing gets in")
	for i in DarkSeal.PULSE_HITS:
		s._t = 1.0 + DarkSeal.PULSE_EVERY * float(i)
		s._hit_cd = 0.0
		await wait_physics_frames(2)
		s.take_hit(_hit())
	assert_true(s.is_active(), "pulse")
	level.queue_free()
	await wait_physics_frames(2)
	a = _seal("sweep")
	level = a[0]
	s = a[1]
	await wait_physics_frames(3)
	s.interact(level.hero)
	for i in DarkSeal.STONES:
		level.hero.global_position = s._pieces[i].global_position + Vector3.UP * 0.05
		await wait_physics_frames(2)
		if s.is_active():
			break
	assert_true(s.is_active(), "sweep")


func test_arms_geometry() -> void:
	assert_true(DarkSeal.arm_hits(Vector2(3, 0), 0.0, 5.0))
	assert_true(DarkSeal.arm_hits(Vector2(-3, 0.2), 0.0, 5.0), "both arms")
	assert_false(DarkSeal.arm_hits(Vector2(0, 3), 0.0, 5.0))
	assert_false(DarkSeal.arm_hits(Vector2(6, 0), 0.0, 5.0))


func test_a_fallen_hero_puts_the_seal_back() -> void:
	var a := _seal("sweep")
	var level: Level = a[0]
	var s: DarkSeal = a[1]
	await wait_physics_frames(3)
	s.interact(level.hero)
	level.hero.state = Hero.State.DEAD
	await wait_physics_frames(2)
	assert_false(s.running)
	assert_eq(s._pieces.size(), 0)


func test_corrupted_things_go_off_after_they_fall() -> void:
	var level := _room([{"id": "i", "type": "enemy", "kind": "corrupted_imp", "at": [6, 4]}])
	await wait_physics_frames(3)
	var e := level._enemies.get_node("i") as Corrupted
	e.die()
	assert_not_null(e.last_burst)
	var at := e.last_burst.global_position
	level.hero.global_position = at + Vector3.UP * 0.05
	var before := level.hero.vitals.quarters
	await wait_physics_frames(20)
	assert_eq(level.hero.vitals.quarters, before, "the circle fills first")
	await wait_physics_frames(roundi(Corrupted.BURST_TIME * 60.0))
	assert_lt(level.hero.vitals.quarters, before)


func test_archer_arrow_keeps_to_its_line() -> void:
	var level := _room([{"id": "a", "type": "enemy", "kind": "void_archer", "at": [6, 2]}])
	await wait_physics_frames(3)
	var e := level._enemies.get_node("a") as VoidArcher
	_put(level, 6, 9)
	e.force_state("windup")
	await wait_physics_frames(roundi((e.windup_time() - VoidArcher.LOCK) * 60.0) + 3)
	assert_true(e.is_locked())
	var way := e._aim_dir
	_put(level, 2, 9)
	await wait_physics_frames(6)
	assert_almost_eq(e._aim_dir.dot(way), 1.0, 0.001, "it no longer follows")
	e.force_state("cast")
	assert_almost_eq(e.last_orb.dir.dot(way), 1.0, 0.001)


func test_guard_shield_and_the_ways_past_it() -> void:
	var fwd := Vector3.FORWARD
	assert_true(ShadowGuard.blocks("chase", fwd, fwd))
	assert_false(ShadowGuard.blocks("chase", fwd, -fwd), "go round")
	assert_false(ShadowGuard.blocks("stagger", fwd, fwd))
	assert_true(ShadowGuard.finds_gap("windup", "shot"))
	assert_false(ShadowGuard.finds_gap("windup", "melee"))
	var level := _room([{"id": "g", "type": "enemy", "kind": "shadow_guard", "at": [6, 4]}])
	await wait_physics_frames(3)
	var e := level._enemies.get_node("g") as ShadowGuard
	_put(level, 6, 8)
	e._facing = PI
	e.rotation.y = PI
	e._state = "chase"
	var front := e.global_position + Vector3(0, 0, 2)
	e.take_hit(_hit("melee", 20, front))
	assert_eq(e.hp, e.max_hp, "on the shield")
	var heavy := _hit("melee", 20, front)
	heavy.stagger = 60
	e.take_hit(heavy)
	assert_eq(e.state(), "stagger", "enough of that and it drops")
	e.take_hit(_hit("melee", 20, front))
	assert_lt(e.hp, e.max_hp)
	e._state = "windup"
	e.take_hit(_hit("shot", 5, front))
	assert_eq(e.state(), "stagger", "a shot finds the gap")


func test_warden_alternates_then_does_both() -> void:
	assert_eq(SealWarden.attack_at(0, false), "ring")
	assert_eq(SealWarden.attack_at(1, false), "circles")
	assert_eq(SealWarden.attack_at(2, true), "both")
	var level := _room([{"id": "w", "type": "enemy", "kind": "seal_warden", "at": [6, 3]}])
	level.hero.invulnerable = true
	await wait_physics_frames(3)
	var e := level._enemies.get_node("w") as SealWarden
	_put(level, 6, 7)
	e.casts = 1
	e.force_state("attack")
	await wait_physics_frames(3)
	assert_eq(get_tree().get_nodes_in_group("dark_burst").size(), 1)


## The citadel's upper rooms are higher than its walls are drawn: battlements stand in.
func test_ramparts_ring_every_high_floor() -> void:
	var l := LevelLayout.load_level("6-D")
	var tops := Ramparts.cells(l)
	assert_gt(tops.size(), 40)
	for row in l.depth:
		for col in l.width:
			if str(l.cell_at(col, row).get("piece", "")) != "floor" or LevelBuilder.floor_height(l.cell_at(col, row)) < 4:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if str(l.cell_at(col + d.x, row + d.y).get("piece", "")) == "wall":
					assert_gte(float(tops.get(Vector2i(col, row) + d, 0.0)), 4.0)


func test_dawn_trials() -> void:
	var s := Game.save
	assert_false(DawnTrials.toggle(s), "not without the seal")
	s.upgrades[DawnTrials.ITEM] = true
	assert_false(DawnTrials.is_on(s), "an old save has them off")
	assert_true(DawnTrials.toggle(s))
	assert_false(DawnTrials.applies(s, "w6-test"), "only levels already cleared")
	s.cleared["w6-test"] = true
	var level := _room([{"id": "i", "type": "enemy", "kind": "corrupted_imp", "at": [6, 4]}])
	await wait_physics_frames(3)
	var def := Db.enemy("corrupted_imp")
	var e := level._enemies.get_node("i") as Enemy
	assert_eq(e.max_hp, roundi(int(def.hp) * DawnTrials.HP))
	assert_eq(int(e._def.damage_q), int(def.damage_q) + 1)
	assert_eq(int(Db.enemy("corrupted_imp").damage_q), int(def.damage_q), "the table is not touched")
	var later := level.spawn_enemy("void_archer", level.layout.world_pos(3, 3))
	await wait_physics_frames(3)
	assert_eq(later.max_hp, roundi(int(Db.enemy("void_archer").hp) * DawnTrials.HP), "late arrivals too")
	var gold := level.result.gold
	e.die()
	await wait_physics_frames(roundi(Enemy.DEATH_TIME * 60.0) + 5)
	assert_gte(level.result.gold, gold + DawnTrials.bonus_for(def))


func test_ending_is_due_once_and_every_scene_is_written() -> void:
	var s := Game.save
	assert_false(Ending.is_due(s))
	s.cleared[Ending.LAST] = true
	assert_true(Ending.is_due(s))
	for hero in Db.HERO_IDS:
		for id in Ending.scenes_for(hero):
			assert_true(Db.dialogue().has(id), id)
	s.seen[Ending.SEEN] = true
	assert_false(Ending.is_due(s))
	assert_true(Ending.is_over(s))


func test_credits_can_be_skipped() -> void:
	var c := Credits.new()
	add_child_autofree(c)
	watch_signals(c)
	await wait_physics_frames(2)
	var ev := InputEventKey.new()
	ev.pressed = true
	c._input(ev)
	assert_signal_not_emitted(c, "closed", "the last talk's press is not a skip")
	c._t = 2.0
	c._input(ev)
	assert_signal_emitted(c, "closed")
