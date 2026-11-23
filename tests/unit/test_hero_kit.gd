extends GutTest
## HeroKit's pure helpers.


func test_spread_single_is_straight() -> void:
	assert_eq(HeroKit.spread_angles(1, 20.0), [0.0] as Array[float])


func test_spread_three_ways() -> void:
	var a := HeroKit.spread_angles(3, 12.0)
	assert_eq(a.size(), 3)
	assert_almost_eq(a[0], deg_to_rad(-12.0), 0.0001)
	assert_almost_eq(a[1], 0.0, 0.0001)
	assert_almost_eq(a[2], deg_to_rad(12.0), 0.0001)


func test_spread_five_is_symmetric() -> void:
	var a := HeroKit.spread_angles(5, 20.0)
	assert_eq(a.size(), 5)
	assert_almost_eq(a[0], -a[4], 0.0001)
	assert_almost_eq(a[2], 0.0, 0.0001)


func test_fire_interval() -> void:
	assert_almost_eq(HeroKit.fire_interval(0.4, 0.0), 0.4, 0.0001)
	assert_almost_eq(HeroKit.fire_interval(0.4, 1.0), 0.2, 0.0001)
	assert_almost_eq(HeroKit.fire_interval(0.4, 0.0, 0.5), 0.2, 0.0001)
