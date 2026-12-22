extends GutTest
## Puzzle objects on the test-puzzles fixture: switches and gates, barriers, brazier and torch,
## hidden platform, hero-only extra, seed vine.

var level: Level
var _real_save: SaveGame = null


func before_each() -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-puzzles", "totoy")


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


## A fresh Game.save for a test that applies results (after_each puts the old one back).
func _fresh_game_save() -> SaveGame:
	_real_save = Game.save
	Game.save = SaveGame.new()
	return Game.save


func _obj(id: String) -> Node:
	return level.world.get_node("Objects/" + id)


func _hit(source: String, element := "", heavy := false) -> HitInfo:
	var i := HitInfo.new()
	i.team = "hero"
	i.source = source
	i.element = element
	i.heavy = heavy
	i.damage = 0
	return i


func _put_hero(col: int, row: int) -> void:
	level.hero.global_position = level.layout.world_pos(float(col), float(row)) + Vector3.UP * 0.05
	level.hero.velocity = Vector3.ZERO


func _reload(hero_id: String) -> void:
	level.load_level("test-puzzles", hero_id)
	await wait_physics_frames(2)


func test_fixture_validates() -> void:
	var errors := LayoutValidator.validate(LevelLayout.parse(Db.level("test-puzzles")))
	assert_eq(errors.size(), 0, "validator errors: %s" % ", ".join(errors))


func test_switch_hit_opens_linked_gate() -> void:
	var gate := _obj("gate_post") as Gate
	assert_false(gate.is_open())
	(_obj("sw_post") as Switch).take_hit(_hit("melee"))
	await wait_physics_frames(2)
	assert_true(gate.is_open())
	assert_eq(gate.collision_layer, 0, "an open gate drops its collision")


func test_rope_ignores_melee() -> void:
	var rope := _obj("sw_rope") as Switch
	rope.take_hit(_hit("melee"))
	rope.take_hit(_hit("lid"))
	rope.take_hit(_hit("spell", "spark"))
	await wait_physics_frames(2)
	assert_false(rope.is_active(), "a rope takes only Nene's shot")
	assert_false((_obj("gate_rope") as Gate).is_open())
	rope.take_hit(_hit("shot", "pebble"))
	await wait_physics_frames(2)
	assert_true(rope.is_active())
	assert_true((_obj("gate_rope") as Gate).is_open())


func test_gate_waits_for_hero_to_clear() -> void:
	var gate := _obj("gate_timed") as Gate
	(_obj("sw_timed") as Switch).take_hit(_hit("melee"))
	await wait_physics_frames(2)
	assert_true(gate.is_open())
	_put_hero(10, 3)
	await wait_seconds(0.5)
	assert_false((_obj("sw_timed") as Switch).is_active(), "the 0.2 s hold has run out")
	assert_true(gate.is_open(), "the gate never closes on the hero")
	_put_hero(10, 5)
	await wait_seconds(0.6)
	assert_false(gate.is_open(), "closes once the hero is clear")
	assert_ne(gate.collision_layer, 0, "collision returns when the rise ends")


func test_gate_closing_reopens_if_entered_mid_rise() -> void:
	var gate := _obj("gate_timed") as Gate
	(_obj("sw_timed") as Switch).take_hit(_hit("melee"))
	await wait_seconds(0.4)
	assert_false((_obj("sw_timed") as Switch).is_active())
	await wait_physics_frames(3)
	assert_eq(gate.collision_layer, 0, "still no collision while rising")
	_put_hero(10, 3)
	await wait_seconds(0.6)
	assert_true(gate.is_open(), "went back down for the hero")
	assert_eq(gate.collision_layer, 0)


func test_wood_barrier_spark_breaks() -> void:
	var bar := _obj("bar_wood") as Barrier
	bar.take_hit(_hit("melee"))
	assert_false(bar.is_broken(), "a light hit does nothing")
	bar.take_hit(_hit("shot", "spark"))
	await wait_physics_frames(2)
	assert_true(bar.is_broken())
	assert_true(bar.is_active(), "a broken barrier is an active source")
	assert_eq(bar.collision_layer, 0)


func test_cracked_barrier_needs_totoy_heavy() -> void:
	var bar := _obj("bar_cracked") as Barrier
	bar.take_hit(_hit("melee"))
	bar.take_hit(_hit("shot", "spark"))
	bar.take_hit(_hit("lid", "", true))
	assert_false(bar.is_broken(), "light melee, spark and a heavy non-melee hit don't break it")
	bar.take_hit(_hit("melee", "", true))
	assert_true(bar.is_broken(), "Totoy's heavy melee breaks it")
	await _reload("nene")
	var bar2 := _obj("bar_cracked") as Barrier
	bar2.take_hit(_hit("melee", "", true))
	assert_false(bar2.is_broken(), "Nene's heavy melee does not")


func test_torch_lights_brazier() -> void:
	var torch := _obj("torch") as Torch
	var brazier := _obj("brazier") as Brazier
	assert_false(brazier.is_active())
	torch.interact(level.hero)
	assert_eq(level.hero.carrying, torch)
	await wait_physics_frames(2)
	assert_eq(torch.get_parent(), level.hero, "carried in the hero's hand")
	var at := brazier.global_position
	level.hero.facing = 0.0
	level.hero.global_position = at + Vector3(0, 0.05, 0.6)
	await wait_physics_frames(6)
	assert_true(brazier.is_active())
	assert_true(brazier.is_in_group("light_source"))
	torch.interact(level.hero)
	assert_null(level.hero.carrying, "interacting again drops it")


func test_hidden_platform_reveal_solidity() -> void:
	var hid := _obj("hid") as HiddenPlatform
	var slabs := hid.get_node("Slabs") as StaticBody3D
	assert_false(hid.is_solid(), "no trail: not solid until revealed")
	hid.reveal(0.3)
	await wait_physics_frames(2)
	assert_true(hid.is_solid())
	assert_ne(slabs.collision_layer, 0)
	_put_hero(7, 5)
	await wait_seconds(0.6)
	assert_true(hid.is_solid(), "stays solid past the reveal while the hero stands on it")
	_put_hero(6, 5)
	await wait_physics_frames(4)
	assert_false(hid.is_solid(), "drops once the hero steps off")
	await wait_physics_frames(2)
	assert_eq(slabs.collision_layer, 0)


func test_extra_only_for_its_hero() -> void:
	var extra := _obj("extra_nene") as ExtraPickup
	assert_eq(extra.prompt(), "Only Nene Tirador")
	extra.interact(level.hero)
	assert_eq(level.found_extras.size(), 0, "Totoy can't take Nene's extra")
	await _reload("nene")
	var extra2 := _obj("extra_nene") as ExtraPickup
	assert_eq(extra2.prompt(), "Take extra")
	extra2.interact(level.hero)
	assert_true(level.found_extras.has("extra_nene"))


func test_seed_grows_vine_ladder() -> void:
	var spot := _obj("seed") as SeedSpot
	spot.take_hit(_hit("shot", "pebble"))
	assert_false(spot.is_active(), "only a seed grows it")
	spot.take_hit(_hit("shot", "seed"))
	assert_true(spot.is_active())
	await wait_physics_frames(2)
	assert_not_null(spot.vine)
	assert_true(spot.vine is Ladder)
	assert_true(spot.vine.is_in_group("ladder"))
	assert_almost_eq(spot.vine.top_y, 2.0, 0.01)
	assert_almost_eq(spot.vine.base_y, 0.0, 0.01)


func test_seed_on_raised_cell_vine_starts_at_its_floor() -> void:
	var spot := _obj("seed_high") as SeedSpot
	spot.take_hit(_hit("shot", "seed"))
	await wait_physics_frames(2)
	assert_not_null(spot.vine)
	assert_almost_eq(spot.vine.base_y, 1.0, 0.01, "base is the h=1 floor")
	assert_almost_eq(spot.vine.top_y, 2.0, 0.01, "top is base + top")


func test_gate_on_raised_cell_uses_its_floor_height() -> void:
	var gate := _obj("gate_high") as Gate
	assert_almost_eq(gate.position.y, 1.0, 0.01, "closed at the h1 floor top")
	var opened: Array = []
	gate.opened_changed.connect(func(on: bool) -> void: opened.append(on))
	(_obj("sw_high") as Switch).take_hit(_hit("melee"))
	await wait_seconds(0.5)
	assert_true(gate.is_open())
	assert_almost_eq(gate.position.y, -2.0, 0.01, "open is 3 m below its own floor")
	_put_hero(12, 7)
	await wait_physics_frames(2)
	assert_true(gate.occupied(), "a hero standing in the raised gate cell is seen")
	assert_eq(opened, [true], "opened_changed fired once")


func test_reopening_a_closing_gate_does_not_re_emit() -> void:
	var gate := _obj("gate_timed") as Gate
	var events: Array = []
	gate.opened_changed.connect(func(on: bool) -> void: events.append(on))
	(_obj("sw_timed") as Switch).take_hit(_hit("melee"))
	await wait_seconds(0.4)
	_put_hero(10, 3)
	await wait_seconds(0.3)
	assert_true(gate.is_open())
	assert_eq(events, [true], "no second opened_changed(true) when the rise is aborted")


func _level_pickups() -> Array:
	return get_tree().get_nodes_in_group("pickup").filter(
			func(n: Node) -> bool: return level.is_ancestor_of(n) and not (n as Pickup).is_taken() \
					and (n as Pickup).marker_id == "")


func test_chest_spills_and_pickups_collect() -> void:
	var chest := _obj("chest") as Chest
	assert_eq(chest.prompt(), "Open")
	assert_eq(_level_pickups().size(), 0)
	chest.interact(level.hero)
	assert_true(chest.is_open())
	assert_true(level.result.taken.has("chest"), "an opened chest stays open on resume")
	await wait_seconds(0.5)
	assert_eq(_level_pickups().size(), 3, "gold, wood and a heart piece spill out")
	assert_eq(level.result.gold, 0, "nothing counts until touched")
	_put_hero(2, 3)
	await wait_seconds(1.0)
	assert_eq(_level_pickups().size(), 0, "the magnet pulls them in")
	assert_eq(level.result.gold, 30)
	assert_eq(int(level.result.mats.get("wood", 0)), 2)
	assert_eq(level.result.heart_pieces, 1)
	chest.interact(level.hero)
	await wait_seconds(0.5)
	assert_eq(_level_pickups().size(), 0, "a chest opens once")
	assert_eq(level.result.gold, 30)


func test_enemy_drop_goes_to_result() -> void:
	Game.rng.seed = 11
	var e := level.spawn_enemy("root_husk_elite", level.layout.world_pos(12.0, 2.0, 0.0) + Vector3.UP * 0.05)
	await wait_physics_frames(2)
	e.die()
	await wait_seconds(Enemy.DEATH_TIME + 0.3)
	assert_eq(int(level.result.kills.get("root_husk_elite", 0)), 1, "the kill is counted")
	assert_eq(level.result.xp, 10, "an elite is worth 10 XP")
	assert_eq(_level_pickups().size(), 2, "gold and metal scraps (chance 1.0)")
	assert_eq(level.result.gold, 0)
	_put_hero(12, 2)
	await wait_seconds(1.0)
	assert_between(level.result.gold, 15, 20)
	assert_eq(int(level.result.mats.get("metal_scraps", 0)), 1)


func test_chest_opened_once_across_replays() -> void:
	var save := _fresh_game_save()
	level.load_level("test-puzzles", "totoy")
	await wait_physics_frames(2)
	(_obj("chest") as Chest).interact(level.hero)
	await wait_seconds(0.5)
	_put_hero(2, 3)
	await wait_seconds(1.0)
	assert_eq(level.result.gold, 30)
	Game.apply_result(level.result)
	assert_true(Campaign.is_taken(save, "test-puzzles", "chest"))
	var gold := save.wallet.gold
	await _reload("totoy")
	var chest := _obj("chest") as Chest
	assert_true(chest.is_open(), "built already open")
	assert_false(chest.is_in_group("interactable"))
	chest.interact(level.hero)
	await wait_seconds(0.6)
	assert_eq(_level_pickups().size(), 0, "an opened chest is empty on a replay")
	assert_eq(level.result.gold, 0)
	assert_eq(save.wallet.gold, gold)


func test_heart_container_once() -> void:
	var save := _fresh_game_save()
	await _reload("totoy")
	assert_true(level.world.has_node("Objects/heart"), "the heart container is there at first")
	_put_hero(14, 1)
	await wait_seconds(0.5)
	assert_eq(level.result.containers, 1)
	assert_eq(level.hero.vitals.max_quarters, 16)
	Game.apply_result(level.result)
	assert_eq(save.profile.max_quarters, 16)
	await _reload("totoy")
	assert_false(level.world.has_node("Objects/heart"), "taken: left out of the replay")
	assert_eq(level.hero.vitals.max_quarters, 16, "the save's hearts carry over")



# --- Plan 4 Task 4: spirit lantern posts, the shrine key and heavy levers ----------------------


func _posts(hero_id := "totoy") -> void:
	level.load_level("test-posts", hero_id)
	await wait_physics_frames(2)


func test_posts_fixture_validates() -> void:
	var errors := LayoutValidator.validate(LevelLayout.parse(Db.level("test-posts")))
	assert_eq(errors.size(), 0, "validator errors: %s" % ", ".join(errors))


func test_kindle_lights_post_and_hit_cancels() -> void:
	await _posts("nene")
	var p1 := _obj("p1") as SpiritLanternPost
	var p2 := _obj("p2") as SpiritLanternPost
	assert_false(p1.is_active())
	assert_eq(p1.kindle_area().call("prompt"), "Kindle")
	assert_true(p1.kindle_area().is_in_group("interactable"))
	p1.kindle_area().call("interact", level.hero)
	assert_true(p1.is_kindling(), "an empty-handed interact starts the kindle")
	await wait_seconds(1.0)
	assert_false(p1.is_active(), "not lit before 3 s")
	await wait_seconds(SpiritLanternPost.KINDLE_TIME - 1.0 + 0.3)
	assert_true(p1.is_active(), "lit after the 3 s kindle")
	assert_true(p1.is_in_group("light_source"))
	assert_false(p1.kindle_area().is_in_group("interactable"), "nothing to kindle once lit")
	# A hit cancels a kindle in progress.
	p2.start_kindle(level.hero)
	await wait_seconds(1.0)
	level.hero.take_damage(1, level.hero.global_position + Vector3(0, 0, -1))
	assert_false(p2.is_kindling(), "the hit cancels it")
	await wait_seconds(SpiritLanternPost.KINDLE_TIME)
	assert_false(p2.is_active(), "and it stays unlit")
	# Spark lights it at once; it can be doused and re-lit.
	p2.take_hit(_hit("spell", "spark"))
	assert_true(p2.is_active(), "a spark lights it")
	p2.douse()
	assert_false(p2.is_active())
	assert_false(p2.is_in_group("light_source"))
	p2.take_hit(_hit("melee"))
	assert_false(p2.is_active(), "melee does not light it")
	p2.take_hit(_hit("shot", "spark"))
	assert_true(p2.is_active(), "re-lit by a spark pellet")


func test_lit_post_reveals_wisp() -> void:
	await _posts("totoy")
	var wisp := level.get_node("Enemies/wisp") as Wisp
	var p3 := _obj("p3") as SpiritLanternPost
	var d := wisp.global_position.distance_to(p3.global_position)
	assert_between(d, Wisp.LIGHT_RADIUS + 0.1, SpiritLanternPost.LIGHT_RADIUS, "beyond a torch's reach, within a post's")
	await wait_physics_frames(2)
	assert_false(wisp.is_lit(), "hidden in the dark")
	p3.light()
	await wait_physics_frames(3)
	assert_true(wisp.is_lit(), "the lit post shows it")
	assert_true(wisp.is_in_group("lockable"))
	p3.douse()
	await wait_physics_frames(3)
	assert_false(wisp.is_lit(), "dark again when doused")


func test_key_gate_locked_until_key() -> void:
	_fresh_game_save()
	await _posts("teks")
	var gate := _obj("key_gate") as Gate
	assert_true(gate.is_locked(), "locked without the key")
	assert_false(gate.is_open())
	var lock := gate.get_node("Lock")
	assert_eq(lock.call("prompt"), "Needs the shrine key")
	assert_false(HUD3D.prompt_enabled_for(lock), "greyed")
	var key := _obj("key") as Pickup
	assert_eq(key.kind, "key_item")
	key.collect()
	assert_true(Game.save.upgrades.has("shrine_key"), "the key goes to save.upgrades at once")
	assert_has(Array(level.result.key_items), "shrine_key")
	assert_has(Array(level.result.opened), "key", "one-time")
	await wait_physics_frames(2)
	assert_false(gate.is_locked())
	assert_true(gate.is_open(), "opens once the key is owned")
	# A later run with the key owned: open at load.
	await _posts("totoy")
	assert_true((_obj("key_gate") as Gate).is_open())
	assert_false((_obj("key_gate") as Gate).is_locked())


func test_heavy_lever_only_totoy() -> void:
	await _posts("nene")
	var lever := _obj("lever") as Lever
	var gate := _obj("root_gate") as Gate
	assert_eq(lever.prompt(), "Too heavy")
	lever.interact(level.hero)
	await wait_physics_frames(2)
	assert_false(lever.is_active(), "Nene can't move it")
	assert_false(gate.is_open())
	await _posts("teks")
	(_obj("lever") as Lever).interact(level.hero)
	assert_false((_obj("lever") as Lever).is_active(), "nor Teks")
	await _posts("totoy")
	lever = _obj("lever") as Lever
	gate = _obj("root_gate") as Gate
	assert_eq(lever.prompt(), "Pull")
	lever.interact(level.hero)
	await wait_physics_frames(2)
	assert_true(lever.is_active(), "Totoy braces it")
	assert_true(gate.is_open(), "and it holds the gate open")
	await wait_seconds(1.0)
	assert_true(gate.is_open(), "for good")


func test_padlocked_gate_ignores_links() -> void:
	_fresh_game_save()
	await _posts("totoy")
	var gate := _obj("key_gate") as Gate
	gate.add_source(_obj("lever"))
	(_obj("lever") as Lever).interact(level.hero)
	await wait_physics_frames(3)
	assert_true(gate.is_locked())
	assert_false(gate.is_open(), "stays shut while padlocked, whatever its sources say")


# --- Polish Task 3: the stuck-block reset -----------------------------------------------------


## A light block on (5, 2) of test-puzzles, pushed once east to (6, 2).
func _pushed_block() -> PushableBlock:
	await wait_physics_frames(2)
	var m := {"id": "blk_reset", "type": "block", "weight": "light", "at": [5, 2]}
	var home := level.layout.world_pos(5.0, 2.0, 0.0)
	var b := LevelBuilder._make_object(level.layout, m, home, 0) as PushableBlock
	b.name = "blk_reset"
	b.position = home
	level.world.get_node("Objects").add_child(b)
	await wait_physics_frames(2)
	assert_eq(b.prompt(), "Push", "no reset before the first push")
	assert_true(b.try_push(Vector3i(1, 0, 0), false, level.layout))
	await wait_seconds(PushableBlock.PUSH_TIME + 0.1)
	return b


func test_block_hold_reset() -> void:
	var b: PushableBlock = await _pushed_block()
	var home := level.layout.world_pos(5.0, 2.0, 0.0)
	assert_almost_eq(b.position.x, level.layout.world_pos(6.0, 2.0, 0.0).x, 0.01, "pushed one cell")
	assert_eq(b.prompt(), "Push (hold: reset)", "the prompt offers the reset after a push")
	assert_false(b.hold_tick(0.5))
	assert_false(b.hold_tick(0.5), "1.0 s is not enough")
	assert_true(b.hold_tick(0.6), "1.5 s of holding starts the reset")
	await wait_seconds(PushableBlock.FADE_TIME * 2.0 + 0.2)
	assert_almost_eq(b.position.distance_to(home), 0.0, 0.01, "back on its home cell")
	assert_false(b.pushed)
	assert_eq(b.prompt(), "Push")
	var mesh: MeshInstance3D = null
	for c in b.get_children():
		if c is MeshInstance3D:
			mesh = c
	assert_almost_eq(mesh.scale.x, 1.0, 0.001, "faded back in")


func test_block_reset_refuses_when_home_blocked() -> void:
	var b: PushableBlock = await _pushed_block()
	var pushed_at := b.position
	_put_hero(5, 2)  # stand on the home cell
	await wait_physics_frames(3)
	for i in 4:
		assert_false(b.hold_tick(0.5), "refused while the home cell is occupied")
	await wait_seconds(PushableBlock.FADE_TIME * 2.0 + 0.1)
	assert_almost_eq(b.position.distance_to(pushed_at), 0.0, 0.01, "it stays put")
	assert_true(b.pushed)


# --- Polish Task 5: gust and switches -----------------------------------------------------------


func test_gust_needs_switch_accepting_gust() -> void:
	var post := _obj("sw_post") as Switch
	post.take_hit(_hit("spell", "gust"))
	assert_false(post.is_active(), "a default switch ignores the gust")
	post.take_hit(_hit("spell", "spark"))
	assert_true(post.is_active(), "but takes the spark (its 'spell')")
	var windy := Switch.new()
	windy.setup({"id": "sw_wind", "accepts": ["gust"], "at": [5, 5]})
	add_child_autofree(windy)
	windy.take_hit(_hit("spell", "spark"))
	assert_false(windy.is_active(), "a gust-only switch ignores the spark")
	windy.take_hit(_hit("spell", "gust"))
	assert_true(windy.is_active(), "and turns on in the wind")
