class_name HeightField
extends RefCounted
## An optional per-level greyscale heightmap (one pixel per grid cell) that gives wall cells
## visual hills. Visual only: collision, the solver and the navmesh never read it.

## Metres for a white pixel; black is 0.
const MAX_M := 8.0
const LEVEL_DIR := "res://data/levels/"

var _img: Image


static func from_image(img: Image) -> HeightField:
	var h := HeightField.new()
	h._img = img
	return h


## `heightmap` as written in the layout -> a path. user:// and res:// are used as-is.
static func resolve_path(value: String) -> String:
	if value.begins_with("user://") or value.begins_with("res://"):
		return value
	return LEVEL_DIR + value


static func file_exists(value: String) -> bool:
	var path := resolve_path(value)
	if path.begins_with("user://"):
		return FileAccess.file_exists(path)
	return ResourceLoader.exists(path)


## The layout's heightmap, or null when it has none or the file is missing/unreadable
## (a warning is pushed in the latter cases; the builder then keeps a flat surround).
static func load_for(l: LevelLayout) -> HeightField:
	# A layout made in code (the lobby's camp) carries its heightmap as an Image.
	var made: Variant = l.data.get("height_image")
	if made is Image:
		return from_image(made)
	if l.heightmap.is_empty():
		return null
	var path := resolve_path(l.heightmap)
	var img: Image = null
	if path.begins_with("user://"):
		if FileAccess.file_exists(path):
			img = Image.load_from_file(path)
	elif ResourceLoader.exists(path):
		# res:// heightmaps are imported as Image (see their .import files), so this is a CPU
		# copy on every renderer; a Texture2D readback would hit the GPU on GLES (Android/Web).
		var res: Resource = load(path)
		if res is Image:
			img = res as Image
		elif res is Texture2D:
			push_warning("heightmap '%s' is imported as a texture; reimport it as Image" % l.heightmap)
			img = (res as Texture2D).get_image()
	if img == null or img.is_empty():
		push_warning("heightmap '%s' could not be loaded" % l.heightmap)
		return null
	return from_image(img)


## The image's size in pixels (one per grid cell).
func size() -> Vector2i:
	return _img.get_size()


## Height in metres of the pixel for a cell, clamped to the image.
func raw_at(col: int, row: int) -> float:
	var x := clampi(col, 0, _img.get_width() - 1)
	var y := clampi(row, 0, _img.get_height() - 1)
	return _img.get_pixel(x, y).r * MAX_M


## Height of the grid corner (ix, iz): the average of the 4 cells around it, except that a
## corner touching any walkable cell sits at that cell's floor height (the highest if several).
func corner_height(l: LevelLayout, ix: int, iz: int) -> float:
	var sum := 0.0
	var floor_h := -INF
	for dz in 2:
		for dx in 2:
			var col := ix - 1 + dx
			var row := iz - 1 + dz
			sum += raw_at(col, row)
			if l.is_walkable(col, row):
				floor_h = maxf(floor_h, float(int(l.cell_at(col, row).get("h", 0))))
	if floor_h > -INF:
		return floor_h
	return sum / 4.0
