extends SceneTree
## Dev tool: lays images out in a grid so several can be looked at in one go.
##   godot --headless --path . -s tools/dev/montage.gd -- out.png columns cell_w cell_h in1.png in2.png ...


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cols := int(a[1])
	var cell := Vector2i(int(a[2]), int(a[3]))
	var files := a.slice(4)
	var out := Image.create(cols * cell.x, ceili(files.size() / float(cols)) * cell.y, false, Image.FORMAT_RGBA8)
	out.fill(Color("#46405a"))
	for i in files.size():
		var im := Image.load_from_file(files[i])
		if im == null:
			continue
		im.convert(Image.FORMAT_RGBA8)
		im.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		out.blend_rect(im, Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
	out.save_png(a[0])
	quit()
