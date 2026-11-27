extends GutTest
## Projectile: hits one hurtbox once, stops at walls, expires at range, ignores its own team.


class Dummy extends Node3D:
	var hits := 0
	var last: HitInfo = null

	func take_hit(info: HitInfo) -> void:
		hits += 1
		last = info


var root: Node3D


func before_each() -> void:
	root = Node3D.new()
	add_child_autofree(root)


func _target(at: Vector3, team := "enemy") -> Dummy:
	var d := Dummy.new()
	root.add_child(d)
	d.global_position = at
	var hb := Hurtbox.new()
	hb.set_team(team)
	hb.owner_node = d
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.0
	cs.shape = cap
	hb.add_child(cs)
	d.add_child(hb)
	return d


func _wall(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 1.0)
	cs.shape = box
	body.add_child(cs)
	root.add_child(body)
	body.global_position = at
	return body


func _shoot(team := "hero", max_range := 16.0, at := Vector3.ZERO) -> Projectile:
	var p := Projectile.new()
	p.info = HitInfo.new()
	p.info.damage = 5
	p.info.team = team
	p.info.source = "shot"
	p.info.element = "pebble"
	p.team = team
	p.dir = Vector3(0, 0, -1)
	p.speed = 20.0
	p.max_range = max_range
	root.add_child(p)
	p.global_position = at
	return p


func test_hits_hurtbox_once() -> void:
	var a := _target(Vector3(0, 0, -5))
	var b := _target(Vector3(0, 0, -7))
	await wait_physics_frames(2)
	var p := _shoot()
	watch_signals(p)
	await wait_physics_frames(60)
	assert_eq(a.hits, 1, "first target hit exactly once")
	assert_eq(b.hits, 0, "one target per shot")
	assert_eq(a.last.element, "pebble")
	assert_eq(a.last.source, "shot")
	assert_almost_eq(a.last.knock.z, -3.0, 0.01)
	assert_false(is_instance_valid(p), "spent shots free themselves")


func test_stops_at_wall() -> void:
	_wall(Vector3(0, 0, -3))
	var behind := _target(Vector3(0, 0, -6))
	await wait_physics_frames(2)
	var p := _shoot()
	var at: Array = []
	p.spent.connect(func(pos: Vector3) -> void: at.append(pos))
	await wait_physics_frames(60)
	assert_eq(behind.hits, 0, "a target behind the wall is never hit")
	assert_eq(at.size(), 1)
	if at.size() == 1:
		assert_almost_eq((at[0] as Vector3).z, -2.5, 0.05, "stops at the wall face")


func test_expires_at_range() -> void:
	var p := _shoot("hero", 4.0)
	var at: Array = []
	p.spent.connect(func(pos: Vector3) -> void: at.append(pos))
	await wait_physics_frames(40)
	assert_false(is_instance_valid(p))
	assert_eq(at.size(), 1)
	if at.size() == 1:
		assert_almost_eq((at[0] as Vector3).length(), 4.0, 0.05)


func test_enemy_team_ignores_enemy_hurtboxes() -> void:
	var same := _target(Vector3(0, 0, -3), "enemy")
	var hero := _target(Vector3(0, 0, -6), "hero")
	await wait_physics_frames(2)
	_shoot("enemy")
	await wait_physics_frames(60)
	assert_eq(same.hits, 0, "an enemy shot passes enemy hurtboxes")
	assert_eq(hero.hits, 1, "and hits the hero behind them")


func test_spawn_inside_wall_does_not_pass() -> void:
	_wall(Vector3(0, 0, -3))  # faces at z -2.5 and -3.5
	var behind := _target(Vector3(0, 0, -6))
	await wait_physics_frames(2)
	var p := _shoot("hero", 16.0, Vector3(0, 0, -2.55))
	var at: Array = []
	p.spent.connect(func(pos: Vector3) -> void: at.append(pos))
	await wait_physics_frames(60)
	assert_eq(behind.hits, 0, "a shot spawned inside a wall never comes out the far side")
	assert_eq(at.size(), 1)
	if at.size() == 1:
		assert_gt((at[0] as Vector3).z, -2.6, "stopped where it started")


func test_shared_hit_set_limits_a_volley_to_one_card_per_target() -> void:
	var a := _target(Vector3(0, 0, -3))
	await wait_physics_frames(2)
	var shared := {}
	var p1 := _shoot("hero", 16.0, Vector3(0, 0, 0))
	var p2 := _shoot("hero", 16.0, Vector3(0, 0, 0))
	p1.shared_hit = shared
	p2.shared_hit = shared
	await wait_physics_frames(60)
	assert_eq(a.hits, 1, "two cards of one volley land one hit on the same target")
