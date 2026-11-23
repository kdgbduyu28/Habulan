extends SceneTree
## Headless sprite cutter. Crops parts out of the owner's concept sheets (white
## background), turns the white around each part transparent and writes PNGs.
##
##   godot --headless -s tools/cut_sprites.gd -- heroes=docs/concept/heroes.webp monsters=docs/concept/monsters.webp
##
## Each argument is `sheet_name=path` (path relative to the project root, or absolute).
## Every rig part in data/rigs.json and every entry of its "extra" array whose
## "sheet" was given is cut; the others are skipped with a note. Rig parts go to
## res://assets/sprites/<rig_id>/<part>.png; extras go to their own "out" path.

const RIGS_PATH := "res://data/rigs.json"
## A pixel counts as background when every channel is at least 255 - this.
const WHITE_TOL := 24
## The 1-px fringe next to cleared pixels is softened when within this tolerance.
const FRINGE_TOL := 60

var _written := 0
var _skipped := 0
var _failed := 0


func _init() -> void:
	var code := _run()
	quit(code)


func _run() -> int:
	var sheets := _parse_args(OS.get_cmdline_user_args())
	if sheets.is_empty():
		printerr("usage: godot --headless -s tools/cut_sprites.gd -- <name>=<sheet path> ...")
		return 2
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(RIGS_PATH))
	if not (doc is Dictionary):
		printerr("cannot read %s" % RIGS_PATH)
		return 2
	var images := {}
	for sname in sheets:
		var img := Image.load_from_file(_abs(sheets[sname]))
		if img == null or img.is_empty():
			printerr("cannot load sheet '%s' from %s" % [sname, sheets[sname]])
			return 2
		img.convert(Image.FORMAT_RGBA8)
		images[sname] = img
		print("sheet %s: %s (%dx%d)" % [sname, sheets[sname], img.get_width(), img.get_height()])

	var rigs: Dictionary = doc.get("rigs", {})
	for rig_id in rigs:
		var rig: Dictionary = rigs[rig_id]
		var sheet := str(rig.get("sheet", ""))
		if not images.has(sheet):
			print("skip rig %s (sheet '%s' not given)" % [rig_id, sheet])
			_skipped += 1
			continue
		for part in rig.get("parts", []):
			var out := "res://assets/sprites/%s/%s.png" % [rig_id, part.name]
			_cut(images[sheet], part.rect, "flood", bool(rig.get("flip", false)), out)

	for e in doc.get("extra", []):
		var sheet := str(e.get("sheet", ""))
		if not images.has(sheet):
			print("skip extra %s (sheet '%s' not given)" % [e.get("id", "?"), sheet])
			_skipped += 1
			continue
		_cut(images[sheet], e.rect, str(e.get("mode", "flood")), bool(e.get("flip", false)), str(e.out))

	print("done: %d written, %d skipped, %d failed" % [_written, _skipped, _failed])
	return 1 if _failed > 0 else 0


func _parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		var i := a.find("=")
		if i <= 0:
			printerr("ignoring argument '%s' (expected name=path)" % a)
			continue
		out[a.substr(0, i)] = a.substr(i + 1)
	return out


func _abs(path: String) -> String:
	if path.begins_with("/") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return ProjectSettings.globalize_path("res://" + path)


func _cut(sheet: Image, rect_a: Array, mode: String, flip: bool, out: String) -> void:
	var r := Rect2i(int(rect_a[0]), int(rect_a[1]), int(rect_a[2]), int(rect_a[3]))
	if not Rect2i(Vector2i.ZERO, sheet.get_size()).encloses(r):
		printerr("rect %s outside the sheet for %s" % [r, out])
		_failed += 1
		return
	var img := sheet.get_region(r)
	img.convert(Image.FORMAT_RGBA8)
	if mode == "flood":
		_clear_background(img)
	if flip:
		img.flip_x()
	var path := _abs(out)
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		printerr("cannot create %s (%d)" % [path.get_base_dir(), err])
		_failed += 1
		return
	err = img.save_png(path)
	if err != OK:
		printerr("cannot write %s (%d)" % [path, err])
		_failed += 1
		return
	print("wrote %s  %dx%d" % [out, img.get_width(), img.get_height()])
	_written += 1


static func _near_white(c: Color, tol: int) -> bool:
	var lim := (255.0 - tol) / 255.0
	return c.r >= lim and c.g >= lim and c.b >= lim


## Near-white pixels connected to the border become transparent (black outlines
## stop the fill), then a 1-px fringe of lighter pixels next to them is softened.
@warning_ignore("integer_division")
static func _clear_background(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var cleared := PackedByteArray()
	cleared.resize(w * h)
	var stack := PackedInt32Array()
	for x in w:
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in h:
		stack.append(y * w)
		stack.append(y * w + w - 1)
	while not stack.is_empty():
		var i: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		if cleared[i] == 1:
			continue
		if not _near_white(img.get_pixel(i % w, i / w), WHITE_TOL):
			continue
		cleared[i] = 1
		var x := i % w
		var y := i / w
		if x > 0:
			stack.append(i - 1)
		if x < w - 1:
			stack.append(i + 1)
		if y > 0:
			stack.append(i - w)
		if y < h - 1:
			stack.append(i + w)

	# Fringe: judged against the flood result only, so it never cascades inward.
	var fringe := {}
	for y in h:
		for x in w:
			var i := y * w + x
			if cleared[i] == 1:
				continue
			var touches := (
				(x > 0 and cleared[i - 1] == 1)
				or (x < w - 1 and cleared[i + 1] == 1)
				or (y > 0 and cleared[i - w] == 1)
				or (y < h - 1 and cleared[i + w] == 1)
			)
			if touches:
				var c := img.get_pixel(x, y)
				if _near_white(c, FRINGE_TOL):
					# 0 at pure white, 1 at the edge of the tolerance.
					var t := clampf((1.0 - minf(c.r, minf(c.g, c.b))) * 255.0 / FRINGE_TOL, 0.0, 1.0)
					fringe[i] = c.a * t
	for i in fringe:
		var c := img.get_pixel(i % w, i / w)
		c.a = fringe[i]
		img.set_pixel(i % w, i / w, c)
	for i in w * h:
		if cleared[i] == 1:
			img.set_pixel(i % w, i / w, Color(1, 1, 1, 0))
