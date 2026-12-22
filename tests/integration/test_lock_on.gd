extends GutTest
## LockOn auto-lock: windup_started is connected for every enemy, so a node that becomes
## lockable only later (a lit wisp) still locks on its wind-up.


class FakeEnemy extends Node3D:
	signal windup_started

	func lock_point() -> Vector3:
		return global_position

	func is_alive() -> bool:
		return true


var root: Node3D
var hero: Node3D
var lock: LockOn


func before_each() -> void:
	root = Node3D.new()
	add_child_autofree(root)
	hero = Node3D.new()
	root.add_child(hero)
	lock = LockOn.new()
	root.add_child(lock)
	lock.setup(hero, null)
	lock.touch_active = true


func _enemy(groups: Array) -> FakeEnemy:
	var e := FakeEnemy.new()
	root.add_child(e)
	e.global_position = Vector3(0, 0, -3)
	for g in groups:
		e.add_to_group(g)
	return e


func test_enemy_hidden_then_lit_auto_locks() -> void:
	var e := _enemy(["enemies"])  # not lockable yet (a hidden wisp)
	await wait_physics_frames(3)
	e.windup_started.emit()
	assert_null(lock.target, "not lockable: ignored")
	e.add_to_group("lockable")
	e.windup_started.emit()
	assert_eq(lock.target, e, "lit later, it locks on its next wind-up")


func test_no_auto_lock_right_after_a_dodge() -> void:
	var e := _enemy(["enemies", "lockable"])
	await wait_physics_frames(3)
	lock._set_target(e)
	lock._on_hero_dodged()
	assert_null(lock.target)
	e.windup_started.emit()
	assert_null(lock.target, "free to get away")
	lock._dodge_free = 0.0
	e.windup_started.emit()
	assert_eq(lock.target, e, "later it locks again")


func test_connects_once() -> void:
	var e := _enemy(["enemies", "lockable"])
	await wait_physics_frames(6)
	assert_eq(e.windup_started.get_connections().size(), 1, "never double-connected")


func test_toggle_without_hero_is_safe() -> void:
	var l := LockOn.new()
	add_child_autofree(l)
	l.toggle()
	assert_null(l.target)
