extends GutTest
## CombatRules: block arc, timed block window, counter damage.

const FWD := Vector3(0, 0, -1)


func test_front_hit_blocked() -> void:
	assert_eq(CombatRules.resolve_block(true, 0.5, FWD, Vector3(0, 0, -1), false), "block")


func test_hit_from_behind_not_blocked() -> void:
	assert_eq(CombatRules.resolve_block(true, 0.5, FWD, Vector3(0, 0, 1), false), "none")


func test_side_edge_of_arc() -> void:
	var a59 := Vector3(sin(deg_to_rad(59.0)), 0, -cos(deg_to_rad(59.0)))
	var a61 := Vector3(sin(deg_to_rad(61.0)), 0, -cos(deg_to_rad(61.0)))
	assert_eq(CombatRules.resolve_block(true, 0.5, FWD, a59, false), "block")
	assert_eq(CombatRules.resolve_block(true, 0.5, FWD, a61, false), "none")


func test_timed_block_window() -> void:
	assert_eq(CombatRules.resolve_block(true, 0.15, FWD, FWD, false), "timed")
	assert_eq(CombatRules.resolve_block(true, 0.3, FWD, FWD, false), "block")


func test_unblockable_ignores_guard() -> void:
	assert_eq(CombatRules.resolve_block(true, 0.1, FWD, FWD, true), "none")


func test_not_guarding_not_blocked() -> void:
	assert_eq(CombatRules.resolve_block(false, 0.1, FWD, FWD, false), "none")


func test_vertical_component_ignored() -> void:
	assert_true(CombatRules.in_guard_arc(FWD, Vector3(0, 5, -1)))
	assert_false(CombatRules.in_guard_arc(FWD, Vector3(0, 5, 0)))


func test_counter_doubles_enemy_damage() -> void:
	assert_eq(CombatRules.enemy_damage(3, true), 6)
	assert_eq(CombatRules.enemy_damage(3, false), 3)
