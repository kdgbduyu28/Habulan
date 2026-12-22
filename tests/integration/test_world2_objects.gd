extends GutTest
## World 2's level objects and enemies, played in the real levels.

var level: Level
var _real_save: SaveGame = null


func after_each() -> void:
	get_tree().paused = false
	if _real_save != null:
		Game.save = _real_save
		_real_save = null


func _load(id: String, calm := true) -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	Game.save.seen[str(Db.level(id).intro_dialogue)] = true
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(id, "totoy")
	await wait_physics_frames(3)
	if calm:
		for e in get_tree().get_nodes_in_group("enemies"):
			(e as Node).process_mode = Node.PROCESS_MODE_DISABLED


func _obj(id: String) -> Node3D:
	for o in level.world.get_node("Objects").get_children():
		if "marker_id" in o and str(o.get("marker_id")) == id:
			return o
	return null


func _put(col: int, row: int) -> void:
	var c := level.layout.cell_at(col, row)
	level.hero.global_position = level.layout.world_pos(col, row, float(LevelBuilder.floor_height(c))) + Vector3.UP * 0.05
	level.hero.velocity = Vector3.ZERO


func test_bounce_caps_land_on_their_cell() -> void:
	await _load("2-2")
	for id in ["cap_up", "cap_r1", "cap_r2", "cap_r3", "cap_a", "cap_b"]:
		var cap := _obj(id) as BounceCap
		assert_not_null(cap, id)
		await wait_seconds(0.45)
		level.hero.global_position = cap.global_position + Vector3.UP * 0.05
		await wait_physics_frames(3)
		assert_eq(level.hero.state, Hero.State.RIDE, "%s throws" % id)
		await wait_seconds(1.3)
		var d := level.hero.global_position - cap.dest
		assert_lt(Vector2(d.x, d.z).length(), 0.6, "%s lands on its cell" % id)
		assert_lt(absf(d.y), 0.4, "%s lands on the floor" % id)


func test_lift_needs_every_crystal() -> void:
	await _load("2-4")
	var lift := _obj("lift") as CrystalLift
	_put(25, 15)
	await wait_physics_frames(6)
	assert_ne(level.hero.state, Hero.State.RIDE, "dead without its crystals")
	_put(22, 20)
	for id in ["gem_south", "gem_isle", "gem_den"]:
		(_obj(id) as ToolPickup).collect()
	await wait_physics_frames(4)
	assert_true(lift.is_on())
	_put(25, 15)
	await wait_seconds(5.0)
	assert_almost_eq(level.hero.global_position.y, 4.0, 0.4, "up on the ledge")
	assert_true(level.result.taken.has("gem_isle"), "kept for a resumed run")


func test_belt_drags_but_never_holds() -> void:
	await _load("2-D")
	var belt := _obj("belt_w") as Conveyor
	assert_lt(belt.push.length(), 5.0)
	_put(21, 37)
	await wait_physics_frames(5)
	var x := level.hero.global_position.x
	await wait_seconds(0.5)
	assert_lt(level.hero.global_position.x, x - 0.5, "carried west")


func test_cog_hurts_on_touch() -> void:
	await _load("2-D")
	var cog := _obj("cog_0") as GearRoller
	var q := level.hero.vitals.quarters
	level.hero.global_position = cog.global_position + Vector3(0.3, 0.05, 0)
	await wait_physics_frames(3)
	assert_lt(level.hero.vitals.quarters, q)


func test_glowbugs_wait_for_their_quest() -> void:
	await _load("2-2")
	var bugs := get_tree().get_nodes_in_group("glowbug")
	assert_eq(bugs.size(), 3)
	await wait_seconds(0.6)
	assert_false((bugs[0] as Node3D).visible, "not before Tanglaw asks")
	Game.save.quests["s_glowbugs"] = {"accepted": true, "progress": 0, "done": false, "claimed": false}
	await wait_seconds(0.6)
	assert_true((bugs[0] as Node3D).visible)
	for b in bugs:
		(b as Glowbug).catch_it()
	assert_true(bool(QuestBook.state(Game.save, "s_glowbugs").done), "three catches finish it")


func test_root_tunnel_needs_the_charm() -> void:
	await _load("2-1")
	var t := _obj("tun_a") as RootTunnel
	level.hero.global_position = t.global_position
	t.interact(level.hero)
	assert_lt(level.hero.global_position.distance_to(t.global_position), 1.0)
	Game.save.upgrades[Loadout.BURROW_CHARM] = true
	t.interact(level.hero)
	assert_lt(level.hero.global_position.distance_to(t.exit_pos), 1.0, "out of the other end")


func test_medicine_reaches_lolo_butil() -> void:
	await _load("2-3")
	var lolo: Npc = null
	for o in get_tree().get_nodes_in_group("interactable"):
		if o is Npc and (o as Npc).npc_id == "lolo_butil":
			lolo = o
	assert_not_null(lolo)
	assert_eq(lolo.receives, "medicine")
	Game.save.quests["s_medicine"] = {"accepted": true, "progress": 0, "done": false, "claimed": false}
	level._after_talk(lolo)
	assert_true(bool(QuestBook.state(Game.save, "s_medicine").done))


# --- enemies --------------------------------------------------------------------------------------

func _hit(dmg: int, from: Vector3, heavy := false, element := "") -> HitInfo:
	var i := HitInfo.new()
	i.team = "hero"
	i.damage = dmg
	i.from_pos = from
	i.heavy = heavy
	i.element = element
	return i


func test_beetle_front_and_back() -> void:
	await _load("2-1")
	var b := level.spawn_enemy("crystal_beetle", level.hero.global_position + Vector3(3, 0, 0)) as CrystalBeetle
	var hp := b.hp
	b.take_hit(_hit(20, b.global_position + b._forward() * 2.0))
	assert_eq(hp - b.hp, 5, "the plate takes most of it")
	hp = b.hp
	b.take_hit(_hit(20, b.global_position - b._forward() * 2.0))
	assert_eq(hp - b.hp, 20, "not from behind")
	hp = b.hp
	b.take_hit(_hit(20, b.global_position + b._forward() * 2.0, true))
	assert_eq(hp - b.hp, 20, "nor a heavy blow")


func test_decoy_copies() -> void:
	await _load("2-1")
	var d := level.spawn_enemy("decoy_spirit", level.hero.global_position + Vector3(4, 0, 0)) as DecoySpirit
	d.alert()
	await wait_physics_frames(3)
	assert_eq(d.living_copies(), 2)
	assert_true(d.has_shadow())
	assert_false(d.copies[0].has_shadow(), "only the real one casts a shadow")
	d.copies[0].take_hit(_hit(1, Vector3.ZERO))
	assert_eq(d.living_copies(), 1, "any hit pops a copy")
	d.die()
	await wait_physics_frames(2)
	assert_eq(d.living_copies(), 0, "they go with it")


func test_brute_is_stunned_by_a_wall() -> void:
	var def := Db.enemy("tunnel_brute")
	assert_eq(TunnelBrute.brute_decide("attack", 3.0, 0.3, def, true, true), "stagger")
	assert_eq(TunnelBrute.brute_decide("attack", 3.0, 0.3, def, true, false), "attack")
	assert_eq(TunnelBrute.brute_decide("stagger", 3.0, 1.0, def, true, false), "stagger", "a long stun")


# --- the King -------------------------------------------------------------------------------------

func _king() -> DuwendeKing:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is DuwendeKing:
			return e
	return null


func test_king_pack_and_pulse() -> void:
	await _load("2-B", false)
	var k := _king()
	assert_not_null(k)
	var back := k.global_position - k._forward() * 2.0
	k.force_state("recover")
	var hp := k.hp
	k.take_hit(_hit(10, back))
	assert_eq(hp - k.hp, 30, "the open pack takes triple")
	k.force_state("pulse")
	k.take_hit(_hit(10, back))
	assert_eq(k.state(), "pulse", "a light hit doesn't stop it")
	k.take_hit(_hit(10, back, true))
	assert_eq(k.state(), "stagger", "a heavy one does")


func test_king_phases_and_death() -> void:
	await _load("2-B", false)
	var k := _king()
	_put(12, 13)
	k.force_state("stalk")
	k.hp = int(k.max_hp * 0.6)
	await wait_physics_frames(3)
	assert_eq(k.state(), "summon")
	assert_eq(k.living_soldiers(), DuwendeKing.SOLDIERS)
	k.force_state("stalk")
	k.hp = int(k.max_hp * 0.3)
	await wait_physics_frames(3)
	assert_eq(k.state(), "shrink")
	assert_not_null(k.safe)
	await wait_seconds(SafeCircle.CLOSE_TIME + 0.3)
	assert_almost_eq(k.safe.radius, DuwendeKing.SAFE_RADIUS, 0.1)
	level.hero.vitals.heal(99)
	k.die()
	await wait_seconds(1.2)
	var exits := level.world.get_node("Objects").get_children().filter(func(o): return o is LevelExit)
	assert_eq(exits.size(), 1, "the exit appears when he falls")
