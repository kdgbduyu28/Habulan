extends GutTest
## Hitbox: each overlapping Hurtbox is hit once per fire(), including targets already inside
## when it fires and targets that wander in while it is active.


class Dummy extends Node3D:
	var hits := 0

	func take_hit(_info: HitInfo) -> void:
		hits += 1


var root: Node3D


func before_each() -> void:
	root = Node3D.new()
	add_child_autofree(root)


func _hitbox() -> Hitbox:
	var hb := Hitbox.new()
	hb.set_team("hero")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	cs.shape = box
	hb.add_child(cs)
	root.add_child(hb)
	return hb


func _target(at: Vector3) -> Dummy:
	var d := Dummy.new()
	root.add_child(d)
	d.global_position = at
	var hb := Hurtbox.new()
	hb.set_team("enemy")
	hb.owner_node = d
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.3
	cs.shape = sph
	hb.add_child(cs)
	d.add_child(hb)
	return d


func _info() -> HitInfo:
	var i := HitInfo.new()
	i.team = "hero"
	i.damage = 3
	return i


func test_already_overlapping_target_is_hit_once() -> void:
	var t := _target(Vector3.ZERO)
	var hb := _hitbox()
	await wait_physics_frames(2)
	hb.fire(_info(), 0.3)
	await wait_physics_frames(6)
	assert_eq(t.hits, 1, "a target inside at fire time is hit, once")
	await wait_seconds(0.4)
	assert_eq(t.hits, 1, "and never again while the box stays live")
	assert_false(hb.is_active(), "the box expires")


func test_second_hurtbox_hit_once_after_first() -> void:
	var a := _target(Vector3.ZERO)
	var b := _target(Vector3(10, 0, 0))
	var hb := _hitbox()
	await wait_physics_frames(2)
	hb.fire(_info(), 0.6)
	await wait_physics_frames(6)
	assert_eq(a.hits, 1)
	assert_eq(b.hits, 0, "out of reach so far")
	b.global_position = Vector3(0.2, 0, 0)
	await wait_physics_frames(6)
	assert_eq(b.hits, 1, "a target entering while live is hit once")
	assert_eq(a.hits, 1, "the first is not hit again")


func test_refire_resets_the_hit_set() -> void:
	var t := _target(Vector3.ZERO)
	var hb := _hitbox()
	await wait_physics_frames(2)
	hb.fire(_info(), 0.1)
	await wait_seconds(0.3)
	assert_eq(t.hits, 1)
	hb.fire(_info(), 0.1)
	await wait_seconds(0.3)
	assert_eq(t.hits, 2, "a new fire() can hit the same target again")


func test_cancel_stops_further_hits() -> void:
	var t := _target(Vector3(10, 0, 0))
	var hb := _hitbox()
	await wait_physics_frames(2)
	hb.fire(_info(), 1.0)
	await wait_physics_frames(3)
	hb.cancel()
	await wait_physics_frames(2)
	t.global_position = Vector3.ZERO
	await wait_physics_frames(6)
	assert_eq(t.hits, 0)
