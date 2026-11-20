extends GutTest
## XpCurve, CombatMath, Cooldown, Readiness, Targeting, Stash.

var rng: RandomNumberGenerator


func before_each() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 42


func _item(uid: String, base := "katad") -> Item:
	var i := Item.new()
	i.uid = uid
	i.base_id = base
	return i


# --- XpCurve ---
func test_xp_to_next() -> void:
	assert_eq(XpCurve.xp_to_next(1), 100)
	assert_eq(XpCurve.xp_to_next(19), 1000)


func test_add_multi_level() -> void:
	assert_eq(XpCurve.add(1, 0, 450), Vector2i(4, 0))
	assert_eq(XpCurve.add(1, 50, 60), Vector2i(2, 10))


func test_cap() -> void:
	assert_eq(XpCurve.add(20, 0, 99999), Vector2i(20, 0))
	assert_eq(XpCurve.add(19, 0, 5000), Vector2i(20, 0))


# --- CombatMath ---
func test_mitigate() -> void:
	assert_almost_eq(CombatMath.mitigate(100, 100), 50.0, 0.001)
	assert_almost_eq(CombatMath.mitigate(100, 0), 100.0, 0.001)


func test_min_damage_one() -> void:
	assert_eq(CombatMath.roll_hit(0.1, 1, 999, 0, 1.5, rng).amount, 1)


func test_crit_always() -> void:
	var h := CombatMath.roll_hit(10, 1, 0, 1.0, 1.5, rng)
	assert_true(h.crit)
	assert_eq(h.amount, 15)


func test_no_crit() -> void:
	var h := CombatMath.roll_hit(10, 2, 0, 0.0, 1.5, rng)
	assert_false(h.crit)
	assert_eq(h.amount, 20)


# --- Cooldown ---
func test_rank1_no_cdr() -> void:
	assert_almost_eq(Cooldown.effective(10, 1, 0), 10.0, 0.001)


func test_rank5() -> void:
	assert_almost_eq(Cooldown.effective(10, 5, 0), 8.0, 0.001)


func test_cdr_capped() -> void:
	assert_almost_eq(Cooldown.effective(10, 1, 0.9), 6.0, 0.001)


# --- Readiness ---
func test_bands() -> void:
	assert_eq(Readiness.of(5, 4), Readiness.GREEN)
	assert_eq(Readiness.of(4, 4), Readiness.GREEN)
	assert_eq(Readiness.of(3, 4), Readiness.YELLOW)
	assert_eq(Readiness.of(2, 4), Readiness.YELLOW)
	assert_eq(Readiness.of(1, 4), Readiness.RED)


# --- Targeting ---
func test_nearest_in_range() -> void:
	var pts := [Vector3(5, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 3)]
	assert_eq(Targeting.nearest_index(Vector3.ZERO, pts, 10.0), 1)
	assert_eq(Targeting.nearest_index(Vector3.ZERO, pts, 1.5), -1)
	assert_eq(Targeting.nearest_index(Vector3.ZERO, [], 10.0), -1)


func test_nearest_ignores_height() -> void:
	var pts := [Vector3(0, 50, 1), Vector3(2, 0, 0)]
	assert_eq(Targeting.nearest_index(Vector3.ZERO, pts, 10.0), 0)


func test_nearest_tie_goes_to_lowest_index() -> void:
	assert_eq(Targeting.nearest_index(Vector3.ZERO, [Vector3(1, 0, 0), Vector3(-1, 0, 0)], 5.0), 0)


# --- Stash ---
func test_capacity_60() -> void:
	var s := Stash.new()
	for n in 60:
		assert_true(s.add(_item("i%d" % n)))
	assert_true(s.is_full())
	assert_false(s.add(_item("extra")))
	assert_eq(s.size(), 60)


func test_take_removes() -> void:
	var s := Stash.new()
	s.add(_item("a"))
	s.add(_item("b"))
	assert_eq(s.take("a").uid, "a")
	assert_null(s.get_item("a"))
	assert_eq(s.size(), 1)
	assert_null(s.take("missing"))


func test_duplicate_uid_rejected() -> void:
	var s := Stash.new()
	assert_true(s.add(_item("a")))
	assert_false(s.add(_item("a")))


func test_stash_roundtrip() -> void:
	var s := Stash.new()
	s.add(_item("a", "bolo"))
	var s2 := Stash.from_dict(s.to_dict())
	assert_eq(s2.get_item("a").base_id, "bolo")
