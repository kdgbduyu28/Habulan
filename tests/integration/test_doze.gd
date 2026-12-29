extends GutTest
## Creatures far from the hero live one tick in Enemy.DOZE_TICKS, and wake at once when it matters.

var level: Level
var foe: Enemy


func before_each() -> void:
	level = Level.new()
	add_child_autofree(level)
	level.load_level("dev-enemies", "totoy")
	foe = level.spawn_enemy("forest_imp", level.hero.global_position + Vector3(2, 0, 0))
	foe.set_physics_process(false)
	foe._state = "idle"
	foe._state_time = 5.0
	foe.velocity = Vector3.ZERO


func _far(d: float) -> void:
	foe.global_position = level.hero.global_position + Vector3(d, 0, 0)


func test_only_the_far_idle_ones_doze() -> void:
	_far(40.0)
	assert_true(foe._dozes())
	_far(20.0)
	assert_false(foe._dozes(), "near enough to be watched")
	_far(40.0)
	foe._state = "chase"
	assert_false(foe._dozes(), "busy")
	foe._state = "idle"
	foe.velocity = Vector3.DOWN
	assert_false(foe._dozes(), "still falling")
	foe.velocity = Vector3.ZERO
	foe.target = null
	assert_false(foe._dozes(), "nobody to be far from")


func test_every_creature_notices_from_well_inside_the_doze_line() -> void:
	for k in Db.enemies():
		var d := Db.enemy(k)
		assert_lt(float(d.get("aggro", 10.0)) + 5.0, maxf(Enemy.DOZE_FAR, float(d.get("aggro", 10.0)) + Enemy.DOZE_MARGIN), k)


func test_a_dozing_one_keeps_time_in_quarters() -> void:
	_far(40.0)
	var t := foe._state_time
	for i in Enemy.DOZE_TICKS * 5:
		foe.velocity = Vector3.ZERO
		foe._physics_process(1.0 / 60.0)
	assert_almost_eq(foe._state_time - t, 5.0 / 60.0, 0.001)


func test_a_far_hit_wakes_it() -> void:
	_far(40.0)
	foe._enter("stagger")
	assert_false(foe._dozes())
