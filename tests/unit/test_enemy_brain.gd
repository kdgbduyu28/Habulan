extends GutTest
## EnemyBrain: pure state transitions for the forest imp.

var _def := {"aggro": 10.0, "attack_range": 1.8, "windup": 0.6, "recover": 0.9}


func test_idle_to_chase_when_seen_in_range() -> void:
	assert_eq(EnemyBrain.decide("idle", 8.0, 0.0, _def, true), "chase")


func test_idle_stays_when_not_seen() -> void:
	assert_eq(EnemyBrain.decide("idle", 8.0, 0.0, _def, false), "idle")
	assert_eq(EnemyBrain.decide("idle", 12.0, 0.0, _def, true), "idle")


func test_chase_to_windup_in_attack_range() -> void:
	assert_eq(EnemyBrain.decide("chase", 1.5, 0.0, _def, true), "windup")
	assert_eq(EnemyBrain.decide("chase", 5.0, 0.0, _def, true), "chase")


func test_windup_waits_full_time() -> void:
	assert_eq(EnemyBrain.decide("windup", 1.0, 0.5, _def, true), "windup")
	assert_eq(EnemyBrain.decide("windup", 1.0, 0.6, _def, true), "attack")


func test_attack_ends_after_quarter_second() -> void:
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.2, _def, true), "attack")
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.25, _def, true), "recover")


func test_recover_is_punish_window() -> void:
	assert_eq(EnemyBrain.decide("recover", 1.0, 0.8, _def, true), "recover")
	assert_eq(EnemyBrain.decide("recover", 1.0, 0.9, _def, true), "chase")


func test_stagger_returns_to_chase() -> void:
	assert_eq(EnemyBrain.decide("stagger", 1.0, 0.5, _def, true), "stagger")
	assert_eq(EnemyBrain.decide("stagger", 1.0, 0.6, _def, true), "chase")


func test_gives_up_when_far() -> void:
	assert_eq(EnemyBrain.decide("chase", 16.0, 0.0, _def, true), "idle")
	assert_eq(EnemyBrain.decide("chase", 14.0, 0.0, _def, true), "chase")


func test_dead_stays_dead() -> void:
	assert_eq(EnemyBrain.decide("dead", 0.5, 5.0, _def, true), "dead")


func test_combo_rewinds_once() -> void:
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.2, _def, true, 1), "attack", "the swing finishes first")
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.25, _def, true, 1), "windup", "a combo goes back to windup")
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.25, _def, true, 0), "recover", "then recovers once spent")


func test_combo_zero_recover() -> void:
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.25, _def, true, 0), "recover")
	assert_eq(EnemyBrain.decide("attack", 1.0, 0.25, _def, true), "recover", "default is Plan 1 behaviour")


## Review Focus 5: a hidden wisp never winds up unseen.
func test_ranged_windup_always_visible() -> void:
	assert_true(RangedBrain.windup_visible())
