extends GutTest
## Toon material factory: caching, outline pass, uniforms.


func test_same_args_return_same_instance() -> void:
	var c := Color("#c8372d")
	assert_same(Toon.material(c), Toon.material(c))


func test_outline_sets_next_pass() -> void:
	var c := Color("#4f7a3a")
	assert_eq(Toon.material(c).next_pass, Toon.outline_material())


func test_no_outline_has_no_next_pass() -> void:
	var c := Color("#e0a526")
	assert_null(Toon.material(c, false).next_pass)


func test_albedo_uniform_set() -> void:
	var c := Color("#6b3fa0")
	assert_eq(Toon.material(c).get_shader_parameter("albedo"), c)


func test_outline_flag_changes_instance() -> void:
	var c := Color("#c8372d")
	assert_ne(Toon.material(c, true), Toon.material(c, false))


func test_emission_changes_instance() -> void:
	var c := Color("#c8372d")
	assert_ne(Toon.material(c, true, Color.BLACK), Toon.material(c, true, Color("#ffcc00")))
