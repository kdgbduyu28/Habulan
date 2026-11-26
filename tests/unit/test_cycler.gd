extends GutTest
## Cycler: ammo / spell cycling.


func test_cycles_in_order_and_wraps() -> void:
	var c := Cycler.new(PackedStringArray(["pebble", "seed", "resin", "spark"]))
	assert_eq(c.current(), "pebble")
	assert_eq(c.next(), "seed")
	assert_eq(c.next(), "resin")
	assert_eq(c.next(), "spark")
	assert_eq(c.next(), "pebble")
	assert_eq(c.current(), "pebble")
	assert_eq(c.index, 0)


func test_empty_is_safe() -> void:
	var c := Cycler.new(PackedStringArray())
	assert_eq(c.current(), "")
	assert_eq(c.next(), "")
