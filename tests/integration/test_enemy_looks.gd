extends GutTest
## Art pass Task 4: code-built folklore enemies (EnemyLook per family) keep their tells and
## flashes.

var level: Level


func after_each() -> void:
	get_tree().paused = false


## A bare enemy of `id` (no level), its class chosen by brain as Level does.
func _spawn(id: String) -> Node3D:
	var def := Db.enemy(id)
	var made := WorldPacks.make_enemy(str(def.get("brain", "melee")))
	if made != null:
		made.setup(id)
		add_child_autofree(made)
		return made
	match str(def.get("brain", "melee")):
		"nest":
			var n: SpiritNest = WorkshopCore.new() if id == "workshop_core" else SpiritNest.new()
			n.setup({"id": "nest", "waves": []})
			add_child_autofree(n)
			return n
		"flier":
			var b := Bat.new()
			b.setup(id)
			add_child_autofree(b)
			return b
		"ranged":
			var w := Wisp.new()
			w.setup(id)
			add_child_autofree(w)
			return w
		"boss_aswang":
			var a := Aswang.new()
			a.setup(id)
			add_child_autofree(a)
			return a
	var e := Enemy.new()
	match str(def.get("brain", "melee")):
		"beetle":
			e = CrystalBeetle.new()
		"brute":
			e = TunnelBrute.new()
		"decoy":
			e = DecoySpirit.new()
		"boss_king":
			e = DuwendeKing.new()
	e.setup(id)
	add_child_autofree(e)
	return e


func _look_of(n: Node3D) -> EnemyLook:
	return n.call("look") as EnemyLook


func test_each_enemy_builds_look() -> void:
	for id: String in Db.enemies():
		var n := _spawn(id)
		var lk := _look_of(n)
		assert_not_null(lk, "%s has a look" % id)
		if lk == null:
			continue
		var meshes := lk.body().find_children("*", "MeshInstance3D", true, false)
		assert_true(meshes.size() >= 3, "%s: %d meshes" % [id, meshes.size()])
		for m in meshes:
			var mi := m as MeshInstance3D
			var mat: Material = mi.material_override
			if n is Enemy and (n as Enemy)._orig_mats.has(mi):
				mat = (n as Enemy)._orig_mats[mi]  # the wisp may be drawn ghosted right now
			assert_true(mat is ShaderMaterial and (mat as ShaderMaterial).shader == Toon.TOON_SHADER,
					"%s: %s is toon" % [id, mi.name])


func test_tell_moves_body() -> void:
	var e := _spawn("forest_imp") as Enemy
	await wait_physics_frames(1)
	var lk := e.look()
	var y0 := lk.body().position.y
	lk.tell(true)
	await wait_seconds(EnemyLook.TELL_TIME + 0.1)
	assert_almost_eq(lk.body().position.y - y0, EnemyLook.TELL_RAISE, 0.02, "the tell rises 0.15")
	assert_gt(lk.body().rotation.x, 0.1, "and leans back")
	lk.tell(false)
	await wait_seconds(EnemyLook.TELL_TIME + 0.1)
	assert_almost_eq(lk.body().position.y, y0, 0.02, "and settles")


func test_windup_triggers_tell() -> void:
	var e := _spawn("forest_imp") as Enemy
	await wait_physics_frames(1)
	e.force_state("windup")
	assert_true(e.look().is_telling(), "the wind-up leans the look back")


func test_hit_squashes() -> void:
	var e := _spawn("root_husk") as Enemy
	await wait_physics_frames(1)
	var info := HitInfo.new()
	info.damage = 1
	info.team = "hero"
	e.take_hit(info)
	assert_almost_eq(e.look().body().scale.y, EnemyLook.HIT_SQUASH.y, 0.05, "squashed")
	await wait_seconds(EnemyLook.HIT_TIME + 0.1)
	assert_almost_eq(e.look().body().scale.y, 1.0, 0.02, "and back")


func test_elite_husk_has_ember_band() -> void:
	var e := _spawn("root_husk_elite") as Enemy
	assert_eq(e.look().find_children("EmberBand", "", true, false).size(), 1)
	var plain := _spawn("root_husk") as Enemy
	assert_eq(plain.look().find_children("EmberBand", "", true, false).size(), 0)


func test_hit_flash_still_white() -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-enemies", "totoy")
	for c in level.get_node("Enemies").get_children():
		if str(c.name) != "imp_l":
			c.queue_free()
	await wait_physics_frames(2)
	var imp := level.get_node("Enemies/imp_l") as Enemy
	assert_not_null(imp)
	var info := HitInfo.new()
	info.damage = 1
	info.team = "hero"
	info.source = "melee"
	imp.take_hit(info)
	Feedback.hero_hit(imp, info, imp.lock_point())
	var lit := 0
	var meshes := imp.look().body().find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if (m as MeshInstance3D).material_overlay != null:
			lit += 1
	assert_eq(lit, meshes.size(), "every look mesh flashes white")
	for region in level.find_children("*", "NavigationRegion3D", true, false):
		(region as NavigationRegion3D).enabled = false


func test_aswang_wings_spread_on_dive_tell() -> void:
	var a := _spawn("aswang") as Aswang
	await wait_physics_frames(1)
	var wings := a.wing_pivots()
	assert_eq(wings.size(), 2)
	var rest: Array[Vector3] = []
	for w in wings:
		rest.append(w.rotation)
	a.force_state("screech")
	await wait_seconds(AswangLook.WING_TIME + 0.1)
	for i in wings.size():
		assert_gt(wings[i].rotation.distance_to(rest[i]), 0.5, "wing %d spreads for the dive tell" % i)
	a.force_state("recover")
	await wait_seconds(AswangLook.WING_TIME + 0.1)
	for i in wings.size():
		assert_almost_eq(wings[i].rotation.distance_to(rest[i]), 0.0, 0.02, "wing %d folds after" % i)


func test_still_parts_are_one_mesh_and_moving_ones_stay_their_own() -> void:
	var imp := _look_of(_spawn("forest_imp"))
	assert_eq(imp.body().find_children("*", "MeshInstance3D", true, false).size(), 3, "body, head, eyes")
	var nest := _look_of(_spawn("spirit_nest")) as NestLook
	assert_true(is_instance_valid(nest.heart()), "the heart still pulses by itself")
	assert_eq(nest.eyes().size(), 3)
	for e in nest.eyes():
		assert_true(is_instance_valid(e))
	var a := imp.body().find_child("Joined*", true, false) as MeshInstance3D
	var b := _look_of(_spawn("forest_imp")).body().find_child("Joined*", true, false) as MeshInstance3D
	assert_same(a.mesh, b.mesh, "two imps share one mesh")
