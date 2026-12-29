extends GutTest
## What a phone is spared (FarDetail), and that nothing a script does to a material is lost.

var level: Level
var fd: FarDetail


func before_each() -> void:
	Display.apply_profile("low")
	level = Level.new()
	add_child_autofree(level)
	level.load_level("dev-enemies", "totoy")
	fd = level.far_detail


func after_each() -> void:
	Display.apply_profile(Display.default_profile())


func _round() -> void:
	for i in fd.piece_count() / FarDetail.BATCH + 2:
		fd._process(0.0)


func _enemy_piece(e: Enemy) -> MeshInstance3D:
	for n in e.look().find_children("*", "MeshInstance3D", true, false):
		if Toon.plain(n.material_override) != null:
			return n
	return null


func _far_enemy() -> Enemy:
	var cam := get_viewport().get_camera_3d()
	var e := level.spawn_enemy("forest_imp", cam.global_position + Vector3(30, 0, 0))
	return e


func test_a_plain_twin_keeps_the_look_but_not_the_line() -> void:
	var m := Toon.material(Color.RED, true, Color.BLUE)
	var twin := Toon.plain(m) as ShaderMaterial
	assert_null(twin.next_pass)
	assert_eq(twin.get_shader_parameter("albedo"), Color.RED)
	assert_eq(twin.get_shader_parameter("emission"), Color.BLUE)
	assert_same(Toon.plain(m), twin, "one twin each")
	assert_null(Toon.plain(Toon.material(Color.RED, false)), "nothing to leave out")
	assert_not_null(m.next_pass, "the original keeps its line")


func test_far_creatures_lose_the_line_and_near_ones_get_it_back() -> void:
	var e := _far_enemy()
	var piece := _enemy_piece(e)
	var own := piece.material_override
	_round()
	assert_true(fd.is_bare(piece))
	assert_same(piece.material_override, own, "the node never notices")
	e.global_position = get_viewport().get_camera_3d().global_position + Vector3(5, 0, 0)
	_round()
	assert_false(fd.is_bare(piece))


func test_the_high_profile_draws_everything() -> void:
	var piece := _enemy_piece(_far_enemy())
	_round()
	assert_gt(piece.visibility_range_end, 0.0)
	Display.apply_profile("high")
	assert_false(fd.on)
	assert_false(fd.is_bare(piece))
	assert_eq(piece.visibility_range_end, 0.0)
	assert_eq(piece.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_freed_pieces_are_forgotten() -> void:
	var e := _far_enemy()
	var before := fd.piece_count()
	e.free()
	for i in 4:
		_round()
	assert_lt(fd.piece_count(), before)


func test_reach_goes_by_size_and_fog() -> void:
	assert_almost_eq(FarDetail.reach(0.06, 0.0), 20.0, 0.01)
	assert_eq(FarDetail.reach(0.01, 0.0), FarDetail.SPECK_NEAR, "never lost close by")
	assert_almost_eq(FarDetail.reach(1.0, 70.0), 70.5, 0.01, "gone where the fog has it")
	assert_gt(FarDetail.reach(1.0, 0.0), 300.0)


func test_a_body_is_one_piece() -> void:
	for id in ["totoy", "nene", "teks", "tao", "villager_a"]:
		var f := Figure.new()
		add_child_autofree(f)
		f.setup_model(id, 1.1)
		var skinned := f.skeleton().find_children("*", "MeshInstance3D", false, false).filter(
				func(m: MeshInstance3D) -> bool: return m.visible and m.skin != null)
		assert_eq(skinned.size(), 1, id)
		assert_gt(skinned[0].mesh.get_aabb().size.y, 1.5, "%s is whole" % id)
