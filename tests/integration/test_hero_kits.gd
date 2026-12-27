extends GutTest
## Hero kits on the dev room: Nene (Task 6), Boy Teks (Task 7). The room's imps are removed so
## nothing interrupts.

var level: Level


func _load(hero_id: String) -> void:
	if level != null and is_instance_valid(level):
		# One level at a time, like the game: the previous one's navmesh must leave the map.
		for region in level.find_children("*", "NavigationRegion3D", true, false):
			(region as NavigationRegion3D).enabled = false
		level.queue_free()
		await wait_physics_frames(1)
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", hero_id)
	for e in get_tree().get_nodes_in_group("lockable"):
		if level.is_ancestor_of(e):
			e.queue_free()
	await wait_physics_frames(2)


func after_each() -> void:
	for a in ["move_forward", "aim", "guard", "attack_light", "interact", "dodge"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	get_tree().paused = false


func _flat_speed() -> float:
	return Vector3(level.hero.velocity.x, 0.0, level.hero.velocity.z).length()


func test_nene_gets_nene_kit() -> void:
	await _load("nene")
	assert_true(level.hero.kit is NeneKit)
	assert_eq((level.hero.kit as NeneKit).current_ammo(), "pebble")


func test_totoy_keeps_totoy_kit_and_teks_gets_teks_kit() -> void:
	await _load("totoy")
	assert_true(level.hero.kit is TotoyKit)
	await _load("teks")
	assert_true(level.hero.kit is TeksKit)


func test_nene_light_shoots() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	kit.light()
	var first := kit.last_shot
	assert_true(is_instance_valid(first), "Light fires without aiming")
	assert_eq(first.info.source, "shot")
	assert_eq(level.hero.figure.state(), "shoot")
	kit.light()
	assert_eq(kit.last_shot, first, "the shot cooldown holds")
	await wait_seconds(0.27)
	kit.light()
	await wait_seconds(0.2)
	assert_ne(kit.last_shot, first, "a press just before the cooldown ends still fires")


func test_quick_shot_spawns_projectile_with_ammo_element() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	kit.aim(true)
	kit.aim(false)
	assert_true(is_instance_valid(kit.last_shot), "a tap fires at once")
	assert_eq(kit.last_shot.get_parent(), level)
	assert_eq(kit.last_shot.info.source, "shot")
	assert_eq(kit.last_shot.info.element, "pebble")
	assert_false(kit.is_aiming(), "a tap never enters aim mode")
	kit.skill()
	await wait_seconds(0.4)
	kit.aim(true)
	kit.aim(false)
	assert_true(is_instance_valid(kit.last_shot))
	assert_eq(kit.last_shot.info.element, "seed")


func test_nene_held_aim_through_dodge_no_tap_shot() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	Input.action_press("aim")
	await wait_physics_frames(2)
	level.hero._enter(Hero.State.DODGE)  # a forced release while Aim stays held
	var waited := 0
	while level.hero.state == Hero.State.DODGE and waited < 120:
		await wait_physics_frames(1)
		waited += 1
	await wait_physics_frames(2)  # the hold is re-asserted, well inside TAP_TIME
	assert_null(kit.last_shot, "no shot from the forced release")
	Input.action_release("aim")
	await wait_physics_frames(2)
	assert_null(kit.last_shot, "releasing a re-armed hold never quick-fires")


func test_skill_cycles_ammo() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	var seen: Array = []
	for i in 4:
		kit.skill()
		seen.append(kit.current_ammo())
	assert_eq(seen, ["seed", "resin", "spark", "pebble"])


func test_aim_slows_walk() -> void:
	await _load("nene")
	Input.action_press("move_forward")
	await wait_seconds(0.5)
	var run := _flat_speed()
	assert_almost_eq(run, 5.5, 0.3, "running before aiming")
	Input.action_press("aim")
	await wait_seconds(0.4)
	assert_true(level.hero.is_aiming())
	assert_true(level.follow_cam.aim, "the camera follows aim mode")
	assert_almost_eq(_flat_speed(), run * Hero.AIM_SPEED_MULT, 0.3, "half speed while aiming")
	Input.action_release("aim")
	await wait_physics_frames(2)
	assert_false(level.hero.is_aiming())


func test_heavy_costs_20_stamina() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	assert_eq(level.hero.vitals.stamina, Vitals.STAMINA_MAX)
	kit.heavy()
	assert_almost_eq(level.hero.vitals.stamina, Vitals.STAMINA_MAX - 20.0, 0.001)
	assert_eq(kit.last_move(), "spin")
	assert_true(kit.busy())


# --- Boy Teks (Task 7) ------------------------------------------------------------------------


## A stand-in for a "hidden" node (or an enemy) that records reveal() calls.
class RevealDummy extends Node3D:
	var revealed := 0.0

	func reveal(seconds: float) -> void:
		revealed = seconds


func _teks() -> TeksKit:
	await _load("teks")
	return level.hero.kit as TeksKit


func _set_spell(kit: TeksKit, spell: String) -> void:
	while kit.current_spell() != spell:
		kit.skill()


func _cast(kit: TeksKit) -> void:
	kit.aim(true)
	kit.aim(false)


## A pushable block made by the builder, placed on `cell` of the dev room.
func _block(weight: String, cell: Vector2i) -> PushableBlock:
	var m := {"id": "blk_" + weight, "type": "block", "weight": weight, "at": [cell.x, cell.y]}
	var pos := level.layout.world_pos(float(cell.x), float(cell.y), 0.0)
	var b := LevelBuilder._make_object(level.layout, m, pos, 0) as PushableBlock
	b.name = "blk_" + weight
	b.position = pos
	level.world.get_node("Objects").add_child(b)
	return b


func test_teks_has_focus_others_dont() -> void:
	await _load("teks")
	assert_not_null(level.hero.vitals.focus)
	assert_eq(level.hero.vitals.focus.value, Focus.MAX)
	await _load("totoy")
	assert_null(level.hero.vitals.focus)
	await _load("nene")
	assert_null(level.hero.vitals.focus)


func test_card_chain_and_fan() -> void:
	var kit: TeksKit = await _teks()
	kit.light()
	assert_eq(kit.last_cards.size(), 1, "first card")
	assert_eq(kit.last_cards[0].info.source, "card")
	assert_eq(kit.last_cards[0].info.damage, 9)
	assert_eq(kit.last_cards[0].get_parent(), level)
	await wait_seconds(0.35)
	kit.light()
	assert_eq(kit.last_cards.size(), 1, "second card")
	await wait_seconds(0.35)
	kit.light()
	assert_eq(kit.last_cards.size(), 3, "the third press throws a 3-card fan")
	await wait_seconds(0.35)
	var before := level.hero.vitals.stamina
	kit.heavy()
	assert_eq(kit.last_cards.size(), 5, "heavy is a fan of 5")
	assert_almost_eq(level.hero.vitals.stamina, before - 20.0, 0.001)
	var a := kit.last_cards[0].dir.angle_to(kit.last_cards[4].dir)
	assert_almost_eq(rad_to_deg(a), 30.0, 0.5, "the fan spans fan_deg")


func test_reveal_calls_hidden_nodes() -> void:
	var kit: TeksKit = await _teks()
	var near := RevealDummy.new()
	near.add_to_group("hidden")
	level.add_child(near)
	near.global_position = level.hero.global_position + Vector3(3, 0, 0)
	var far := RevealDummy.new()
	far.add_to_group("hidden")
	level.add_child(far)
	far.global_position = level.hero.global_position + Vector3(0, 0, 9)
	var foe := RevealDummy.new()
	foe.add_to_group("enemies")
	level.add_child(foe)
	foe.global_position = level.hero.global_position + Vector3(-4, 0, 0)
	_set_spell(kit, "reveal")
	_cast(kit)
	assert_eq(near.revealed, 10.0, "within 8 m")
	assert_eq(far.revealed, 0.0, "beyond 8 m")
	assert_eq(foe.revealed, 10.0, "enemies in range are revealed too")
	assert_almost_eq(level.hero.vitals.focus.value, 80.0, 0.001)


func test_spark_spends_15_and_spawns_spark_projectile() -> void:
	var kit: TeksKit = await _teks()
	_set_spell(kit, "spark")
	_cast(kit)
	assert_true(is_instance_valid(kit.last_spark), "a tap fires the spark at once")
	assert_eq(kit.last_spark.info.source, "spell")
	assert_eq(kit.last_spark.info.element, "spark")
	assert_eq(kit.last_spark.info.damage, 18)
	assert_almost_eq(kit.last_spark.max_range, 10.0, 0.001)
	assert_almost_eq(level.hero.vitals.focus.value, 85.0, 0.001)


func test_gust_pushes_light_block_not_heavy() -> void:
	var kit: TeksKit = await _teks()
	# The hero starts on (2, 6) facing north (-Z); (2, 5) is the cell in front.
	var light := _block("light", Vector2i(2, 5))
	await wait_physics_frames(2)
	_set_spell(kit, "gust")
	_cast(kit)
	await wait_seconds(0.6)
	assert_almost_eq(light.position.z, level.layout.world_pos(2.0, 4.0, 0.0).z, 0.05, "pushed one cell north")
	light.free()
	var heavy := _block("heavy", Vector2i(2, 5))
	var z0 := heavy.position.z
	await wait_physics_frames(2)
	_cast(kit)
	await wait_seconds(0.6)
	assert_almost_eq(heavy.position.z, z0, 0.001, "gust never moves a heavy block")


func test_ward_blocks_hit() -> void:
	var kit: TeksKit = await _teks()
	_set_spell(kit, "ward")
	var stamina := level.hero.vitals.stamina
	_cast(kit)
	assert_true(kit.ward_active())
	assert_almost_eq(level.hero.vitals.focus.value, 75.0, 0.001)
	level.hero.take_damage(4, level.hero.global_position + Vector3(0, 0, -2))
	assert_eq(level.hero.vitals.quarters, 12, "the ward blocks the hit")
	assert_eq(level.hero.vitals.stamina, stamina, "and costs no stamina")
	await wait_seconds(3.2)
	assert_false(kit.ward_active(), "it lasts ward_time")


func test_no_focus_no_cast() -> void:
	var kit: TeksKit = await _teks()
	var dummy := RevealDummy.new()
	dummy.add_to_group("hidden")
	level.add_child(dummy)
	dummy.global_position = level.hero.global_position + Vector3(2, 0, 0)
	level.hero.vitals.focus.value = 10.0
	watch_signals(kit)
	_set_spell(kit, "reveal")
	_cast(kit)
	assert_signal_emitted(kit, "focus_short")
	assert_eq(dummy.revealed, 0.0, "nothing is cast")
	assert_eq(level.hero.vitals.focus.value, 10.0, "nothing is spent")
	_set_spell(kit, "spark")
	_cast(kit)
	assert_null(kit.last_spark, "no spark without focus")
	assert_eq(level.hero.vitals.focus.value, 10.0)
	_set_spell(kit, "ward")
	_cast(kit)
	assert_false(kit.ward_active())
	assert_eq(level.hero.vitals.focus.value, 10.0, "never negative, never spent short")


func test_held_cast_through_dodge_does_not_recast() -> void:
	var kit: TeksKit = await _teks()
	_set_spell(kit, "reveal")
	_send("guard", true)
	# After a slow load several physics steps can run before the queued press is delivered.
	for i in 30:
		await wait_physics_frames(1)
		if level.hero.vitals.focus.value < 90.0:
			break
	assert_almost_eq(level.hero.vitals.focus.value, 80.0, 0.5, "the press casts reveal once")
	level.hero._enter(Hero.State.DODGE)  # a forced release while Cast stays held
	await wait_seconds(0.6)
	var f := level.hero.vitals.focus.value
	assert_gt(f, 79.5, "re-asserting the held button casts nothing")
	assert_lt(f, 83.0, "only regen since the cast")
	_send("guard", false)
	await wait_physics_frames(2)
	# Spark: the held button re-arms aim after the dodge but never fires on its own.
	_set_spell(kit, "spark")
	level.hero.vitals.focus.refill()
	_send("guard", true)
	await wait_physics_frames(2)
	level.hero._enter(Hero.State.DODGE)
	await wait_seconds(0.4)
	assert_null(kit.last_spark, "no spark from the forced release")
	await wait_seconds(0.3)
	assert_true(kit.is_aiming(), "the re-armed hold aims again")
	assert_null(kit.last_spark, "and does not auto-fire")
	_send("guard", false)
	for i in 30:  # as above, a busy machine delivers the release late
		await wait_physics_frames(1)
		if kit.last_spark != null:
			break
	assert_not_null(kit.last_spark, "releasing the aimed hold fires")
	assert_almost_eq(level.hero.vitals.focus.value, 85.0, 0.5, "focus spent once")


func test_ward_lets_unblockable_through() -> void:
	var kit: TeksKit = await _teks()
	_set_spell(kit, "ward")
	_cast(kit)
	var info := HitInfo.new()
	info.damage_q = 4
	info.unblockable = true
	info.from_pos = level.hero.global_position + Vector3(0, 0, -2)
	level.hero.take_hit(info)
	assert_lt(level.hero.vitals.quarters, 12, "an unblockable hit goes through the ward")


# --- HUD and touch labels (Task 12) -----------------------------------------------------------


func test_button_labels_per_hero() -> void:
	var want := {
		"totoy": {"guard": "Guard", "skill": "Lid"},
		"nene": {"guard": "Aim", "skill": "Ammo"},
		"teks": {"guard": "Cast", "skill": "Spell"},
	}
	for id in want:
		await _load(id)
		assert_eq(level.hero.kit.button_labels(), want[id], "%s kit labels" % id)
		assert_eq(level.touch.hero_label, str(want[id]["guard"]), "%s touch Guard/Aim label" % id)
		assert_eq(level.touch.skill_label, str(want[id]["skill"]), "%s touch Skill label" % id)
	assert_eq((autofree(HeroKit.new()) as HeroKit).button_labels(), {"guard": "Guard", "skill": "Skill"}, "base default")


func test_hud_tool_chip_text() -> void:
	await _load("totoy")
	assert_eq(level.hud.tool_text(), "Lid")
	assert_false(level.hud.tool_dimmed())
	await _load("nene")
	assert_eq(level.hud.tool_text(), "Pebble")
	level.hero.kit.skill()
	assert_eq(level.hud.tool_text(), "Seed")
	await _load("teks")
	assert_eq(level.hud.tool_text(), "Reveal 20")
	level.hero.kit.skill()
	assert_eq(level.hud.tool_text(), "Spark 15")
	(level.hero.kit as TeksKit).focus_short.emit("spark")
	assert_true(level.hud.focus_flashing(), "a short cast flashes the focus bar")


## Real input events (not Input.action_press) so the press is "just pressed" in the next
## physics frame, the way a key or button press arrives in the game.
func _send(action: String, on: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)


func test_fan_cards_share_one_hit_set() -> void:
	var kit: TeksKit = await _teks()
	kit.heavy()
	assert_eq(kit.last_cards.size(), 5)
	var shared: Dictionary = kit.last_cards[0].shared_hit
	for c in kit.last_cards:
		assert_true(is_same(c.shared_hit, shared), "every card of a fan shares the hit set")
	await wait_seconds(0.35)
	kit.light()
	var single_a: Dictionary = kit.last_cards[0].shared_hit
	assert_false(is_same(single_a, shared), "a light-chain card has its own set")


func test_loadout_reaches_kit_stats() -> void:
	await _load("totoy")
	assert_almost_eq(level.hero.kit.stat("light_damage", 0.0), 10.0, 0.0001, "Loadout.default with no Game save changes")
	var s := SaveGame.new()
	s.wallet.add("gold", 1000)
	s.wallet.add("wood", 20)
	s.wallet.add("metal_scraps", 20)
	assert_true(Upgrades.buy(s, "arnis_grip"))
	s.profile.add_xp(60 + 100)
	level.hero.setup("totoy", level.layout, Loadout.build(s, "totoy"))
	await wait_physics_frames(1)
	var kit := level.hero.kit as HeroKit
	assert_true(kit is TotoyKit)
	assert_almost_eq(kit.stat("light_damage", 0.0), 12.0, 0.0001, "the grip reaches the kit")
	assert_almost_eq(level.hero.vitals.stamina_max, 110.0, 0.0001, "level 3: +10 stamina")
	assert_eq(level.hero.vitals.stamina, 110.0)
	assert_almost_eq(level.hero.damage_mult, 1.06, 0.0001)
	assert_eq(kit.out_damage(12), 13, "12 x 1.06 = 12.72, rounded")
	assert_eq(kit.out_damage(1), 1)
	assert_eq(kit.out_damage(0), 0, "zero-damage hits stay zero")
	level.hero.damage_mult = 0.01
	assert_eq(kit.out_damage(5), 1, "a real hit never rounds down to 0")


func test_hud_objective_from_marker() -> void:
	await _load("totoy")
	assert_eq(level.hud.objective_text(), "Reach the checkpoint", "the first objective marker's text")
	var cp_at: Vector3 = level._marker_pos(level.layout.marker("obj_cp"))
	assert_lt((level.hud.compass_target() as Vector3).distance_to(cp_at), 0.01, "the compass points at it")
	level.hero.global_position = cp_at + Vector3.UP * 0.05
	await wait_physics_frames(2)
	assert_eq(level.hud.objective_text(), "Find the exit", "reached: the next marker")
	var exit_at: Vector3 = level._marker_pos(level.layout.marker("obj_exit"))
	assert_lt((level.hud.compass_target() as Vector3).distance_to(exit_at), 0.01)
	var b := Compass.bearing(Vector3(0, 0, -1), Vector3.ZERO, Vector3(1, 0, 0))
	assert_almost_eq(b, PI / 2.0, 0.001, "right is positive")
	assert_almost_eq(Compass.offset(b), Compass.WIDTH / 2.0, 0.001)


func test_damage_numbers_toggle() -> void:
	await _load("totoy")
	var old: Variant = Game.save.settings.get("damage_numbers", false)
	var e := level.spawn_enemy("forest_imp", level.hero.global_position + Vector3(0, 0, -3))
	await wait_physics_frames(1)
	var info := HitInfo.new()
	info.damage = 1
	Game.save.settings["damage_numbers"] = false
	e.take_hit(info)
	assert_eq(get_tree().get_nodes_in_group(HUD3D.NUMBER_GROUP).size(), 0, "off by default")
	Game.save.settings["damage_numbers"] = true
	e.take_hit(info)
	assert_eq(get_tree().get_nodes_in_group(HUD3D.NUMBER_GROUP).size(), 1, "one number per hit")
	Game.save.settings["damage_numbers"] = old


# --- pushing with Interact, dodging out of a lock -----------------------------------------------


func _tap_interact(frames := 3) -> void:
	_send("interact", true)
	await wait_physics_frames(frames)
	_send("interact", false)
	await wait_physics_frames(2)


## The hero starts on (2, 6) facing north; the block sits on (2, 5).
func test_interact_press_pushes_light_block_for_every_hero() -> void:
	for id in Db.HERO_IDS:
		await _load(id)
		var b := _block("light", Vector2i(2, 5))
		await wait_physics_frames(3)
		assert_eq(HUD3D.prompt_for(level.hero.interact_target, level.hero), "Push", id)
		await _tap_interact()
		await wait_seconds(0.6)
		assert_almost_eq(b.position.z, level.layout.world_pos(2.0, 4.0, 0.0).z, 0.05, "%s: one cell" % id)
		await _tap_interact()
		await wait_seconds(0.6)
		assert_almost_eq(b.position.z, level.layout.world_pos(2.0, 3.0, 0.0).z, 0.05, "%s: a second tap" % id)
		_send("interact", true)
		await wait_seconds(2.2)
		_send("interact", false)
		await wait_physics_frames(2)
		assert_false(b.pushed, "%s: holding still sends it home" % id)
		assert_almost_eq(b.position.z, level.layout.world_pos(2.0, 5.0, 0.0).z, 0.05, id)


func test_first_press_held_does_not_reset() -> void:
	await _load("teks")
	var b := _block("light", Vector2i(2, 5))
	await wait_physics_frames(3)
	_send("interact", true)
	await wait_seconds(2.6)
	_send("interact", false)
	await wait_physics_frames(2)
	assert_almost_eq(b.position.z, level.layout.world_pos(2.0, 4.0, 0.0).z, 0.05, "pushed once, not sent home")


func test_heavy_block_only_for_totoy() -> void:
	for id in Db.HERO_IDS:
		await _load(id)
		var b := _block("heavy", Vector2i(2, 5))
		var z0 := b.position.z
		await wait_physics_frames(3)
		var strong: bool = id == "totoy"
		assert_eq(HUD3D.prompt_for(level.hero.interact_target, level.hero),
				"Push" if strong else "Too heavy: Totoy only", id)
		assert_eq(HUD3D.prompt_enabled_for(level.hero.interact_target, level.hero), strong, id)
		await _tap_interact()
		await wait_seconds(0.6)
		assert_eq(absf(b.position.z - z0) > 1.0, strong, "%s moves it: %s" % [id, strong])


func test_dodge_releases_lock() -> void:
	await _load("nene")
	var foe := Node3D.new()
	level.add_child(foe)
	foe.global_position = level.hero.global_position + Vector3(0, 0, -4)
	level.lock_on._set_target(foe)
	assert_eq(level.hero.lock_target, foe)
	level.hero.traversal.try_dodge(Vector3(0, 0, 1))
	assert_null(level.lock_on.target, "the dodge lets go")
	assert_null(level.hero.lock_target)
	assert_eq(level.hero.state, Hero.State.DODGE)


func test_holding_the_spell_button_casts_the_ward() -> void:
	var kit: TeksKit = await _teks()
	_set_spell(kit, "spark")
	_send("skill", true)
	await wait_seconds(0.6)
	assert_true(kit.ward_active(), "held: the ward is up")
	assert_eq(kit.current_spell(), "spark", "and the chosen spell is kept")
	var f := level.hero.vitals.focus.value
	assert_almost_eq(f, 75.0, 2.0, "paid once")
	_send("skill", false)
	await wait_physics_frames(2)
	kit._ward_t = 0.0
	_send("skill", true)
	await wait_physics_frames(3)
	_send("skill", false)
	await wait_seconds(0.5)
	assert_eq(kit.current_spell(), "gust", "a tap still goes to the next spell")
	assert_false(kit.ward_active())


func test_letting_go_of_an_aim_fires_once() -> void:
	await _load("nene")
	var kit := level.hero.kit as NeneKit
	kit.aim(true)
	await wait_seconds(0.3)
	assert_true(kit.is_aiming())
	kit.aim(false)
	assert_true(is_instance_valid(kit.last_shot), "letting go shoots, as the tutorial says")
	await wait_seconds(0.5)
	kit.last_shot = null
	kit.aim(true)
	await wait_seconds(0.3)
	kit.light()
	assert_not_null(kit.last_shot, "attack shoots while aiming")
	kit.last_shot = null
	await wait_seconds(0.5)
	kit.aim(false)
	assert_null(kit.last_shot, "and then letting go does not shoot again")
	kit.aim(true)
	await wait_seconds(0.3)
	kit.cancel_aim()
	assert_null(kit.last_shot, "a dodge drops the aim without a shot")
