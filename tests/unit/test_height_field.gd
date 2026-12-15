extends GutTest
## HeightField: the optional per-level greyscale heightmap.


func _image(values: Array, w: int) -> Image:
	var h := ceili(values.size() / float(w))
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var v: float = values[y * w + x]
			img.set_pixel(x, y, Color(v, v, v))
	return img


func _layout(extra: Dictionary = {}) -> LevelLayout:
	var d := {
		"id": "t", "name": "T",
		"legend": {"#": {"piece": "wall"}, "^": {"piece": "floor", "h": 1}},
		"grid": ["##", "#^"],
		"markers": [],
	}
	d.merge(extra)
	return LevelLayout.parse(d)


func test_raw_scales_grey_to_metres() -> void:
	var hf := HeightField.from_image(_image([0.0, 1.0], 2))
	assert_almost_eq(hf.raw_at(0, 0), 0.0, 0.01)
	assert_almost_eq(hf.raw_at(1, 0), 8.0, 0.01)


func test_raw_clamps_outside() -> void:
	var hf := HeightField.from_image(_image([0.0, 1.0], 2))
	assert_eq(hf.raw_at(5, 9), hf.raw_at(1, 0))
	assert_eq(hf.raw_at(-3, -3), hf.raw_at(0, 0))


func test_corner_snaps_to_walkable_floor() -> void:
	var l := _layout()
	var hf := HeightField.from_image(_image([1.0, 1.0, 1.0, 1.0], 2))
	assert_almost_eq(hf.corner_height(l, 1, 1), 1.0, 0.001)
	assert_almost_eq(hf.corner_height(l, 0, 0), 8.0, 0.01)


func test_missing_file_is_layout_error() -> void:
	var l := _layout({"heightmap": "nope.png"})
	assert_true(l.errors.has("heightmap 'nope.png' not found"))


func test_no_field_means_null() -> void:
	var l := _layout()
	assert_eq(l.heightmap, "")
	assert_null(HeightField.load_for(l))


func test_shipped_heightmap_loads_as_image() -> void:
	# The World 1 heightmaps are imported as Image (no GPU readback on GLES exports).
	var l := LevelLayout.load_level("1-1")
	assert_false(l.heightmap.is_empty(), "1-1 has a heightmap")
	assert_true(load(HeightField.resolve_path(l.heightmap)) is Image, "imported as Image")
	var hf := HeightField.load_for(l)
	assert_not_null(hf)
	assert_eq(hf.size(), Vector2i(l.width, l.depth), "one pixel per cell")
	var top := 0.0
	for r in l.depth:
		for c in l.width:
			top = maxf(top, hf.raw_at(c, r))
	assert_gt(top, 0.0, "the hills are not flat")
