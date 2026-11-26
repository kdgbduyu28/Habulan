extends GutTest
## NestRules: spirit-nest phases.

var _waves := [["forest_imp", "forest_imp"], ["shadow_bat", "shadow_bat", "shadow_bat"], ["root_husk", "forest_imp"]]


func test_cycle_spawning_closed_open() -> void:
	var r := NestRules.new(_waves, 6.0)
	assert_eq(r.phase, "closed")
	assert_false(r.started)
	r.start()
	assert_eq(r.phase, "spawning")
	assert_eq(r.wave, 0)
	assert_eq(r.spawn_list(), ["forest_imp", "forest_imp"])
	r.on_spawned()
	assert_eq(r.phase, "closed")
	r.on_wave_cleared()
	assert_eq(r.phase, "open")
	r.tick(5.9)
	assert_eq(r.phase, "open")
	r.tick(0.2)
	assert_eq(r.phase, "spawning")
	assert_eq(r.wave, 1)
	assert_eq(r.spawn_list().size(), 3)


func test_damage_only_when_open() -> void:
	var r := NestRules.new(_waves, 6.0)
	assert_false(r.can_take_damage(), "not started")
	r.start()
	assert_false(r.can_take_damage(), "spawning")
	r.on_spawned()
	assert_false(r.can_take_damage(), "closed")
	r.on_wave_cleared()
	assert_true(r.can_take_damage(), "open")
	r.on_damage(40)
	assert_eq(r.phase, "open", "still alive")


func test_last_wave_repeats() -> void:
	var r := NestRules.new([["forest_imp"], ["shadow_bat"]], 1.0)
	r.start()
	for i in 4:
		r.on_spawned()
		r.on_wave_cleared()
		r.tick(1.5)
	assert_eq(r.phase, "spawning")
	assert_eq(r.wave, 1, "the last wave cycles forever")
	assert_eq(r.spawn_list(), ["shadow_bat"])


func test_dead_is_final() -> void:
	var r := NestRules.new(_waves, 6.0)
	r.start()
	r.on_spawned()
	r.on_wave_cleared()
	r.on_damage(0)
	assert_eq(r.phase, "dead")
	r.start()
	r.on_spawned()
	r.on_wave_cleared()
	r.tick(10.0)
	assert_eq(r.phase, "dead")
	assert_false(r.can_take_damage())
