class_name LevelLayout
extends RefCounted
## A parsed data/levels/<id>.json: the character grid resolved to cells, plus markers and
## links. Row 0 is north (-Z), column 0 is west (-X). Problems found while parsing go to
## `errors`; parse() never returns null and never crashes on odd input.

const PIECES: PackedStringArray = ["floor", "wall", "ramp", "ladder", "crawl", "void", "bridge", "water"]
## `bridge` is walkable at its `h`; `water` is not (entering it is a fall-out, like void).
const WALKABLE: PackedStringArray = ["floor", "ramp", "ladder", "crawl", "bridge"]
## Level key `theme`: "dev" (placeholder boxes), "forest" (trees, grass, moonlight), "shrine"
## (the forest look with stone walls and a roof) or "burrow" (World 2: earth, roots, underground).
const THEMES: PackedStringArray = ["dev", "forest", "shrine", "burrow"]
## Decoration markers: built by LevelBuilder, ignored by the validator (beyond being in the grid).
const DECOR_TYPES: PackedStringArray = [
	"lantern", "hut", "rock", "log", "shrine_stone", "fence", "grave", "hint",
	"balete", "well", "kalesa", "anito", "ruin", "campfire", "bangka", "bunting",
	"giant_mushroom", "crystals", "acorn", "slipper", "matchbox", "spool", "spoon", "stall",
	"duwende_house", "root_arch", "music_box", "button", "gears",
]
## Decoration too big to walk through: `size` x `size` cells from `at`, every one a wall cell
## (the wall's own collision box is what stops the hero).
const SOLID_DECOR: PackedStringArray = [
	"hut", "balete", "well", "kalesa", "anito", "ruin",
	"giant_mushroom", "crystals", "acorn", "slipper", "matchbox", "spool", "spoon", "stall",
	"duwende_house", "music_box", "gears",
]
const DIRS: PackedStringArray = ["", "n", "e", "s", "w"]
## Height (m) of a plain wall (Kit.WALL_HEIGHT reads this).
const WALL_HEIGHT: float = 3.0
## Hint marker `kind`s LevelBuilder knows how to draw.
const HINT_KINDS: PackedStringArray = ["glow", "scratch", "prints"]
const MARKER_TYPES: PackedStringArray = [
	"start", "checkpoint", "enemy", "block", "exit", "camera_volume",
	"switch", "plate", "gate", "barrier", "brazier", "torch", "hidden", "trail", "extra",
	"seed_spot", "nest", "chest", "heart", "folklore", "objective",
	"lantern", "hut", "rock", "log", "shrine_stone", "fence", "grave", "hint",
	"balete", "well", "kalesa", "anito", "ruin", "campfire", "bangka", "bunting",
	"giant_mushroom", "crystals", "acorn", "slipper", "matchbox", "spool", "spoon", "stall",
	"duwende_house", "root_arch", "music_box", "button", "gears",
	"npc", "quest_item", "trap", "secret",
	"spirit_lantern_post", "key_item", "lever", "encounter",
	"bounce", "tool", "lift", "conveyor", "roller", "glowbug", "root_tunnel",
]

var id: String = ""
var name: String = ""
var cell: float = 2.0
var kill_y: float = -10.0
var width: int = 0
var depth: int = 0
var errors: PackedStringArray = PackedStringArray()
var links: Array = []
## Whether the validator demands a hero-only extra for every hero (level JSON `extras_required`).
var extras_required := true
## Whether every non-secret switch/barrier/lever needs a `hint` marker within 3 cells (`hints_required`).
var hints_required := false
## The level JSON's `objective` line for the HUD (when no objective marker or main quest names one).
var objective := ""
## Look of the level (THEMES).
var theme := "dev"
## The time of night (Moods.NAMES); "" uses the theme's default.
var mood := ""
## Whether a shrine-theme level has no roof (level key `open_sky`), so the sky shows.
var open_sky := false
## Seed for the theme's scatter (tree positions, floor jitter): level key `seed`, else the id's hash.
var scatter_seed := 0
## The raw level JSON, for keys only the Level reads (intro_dialogue).
var data: Dictionary = {}
## Optional greyscale heightmap for visual hills (level key `heightmap`, see HeightField).
var heightmap := ""

static var _marker_types := PackedStringArray()

var _cells: Array[Array] = []
var _markers: Array = []


## Every marker type, the packs' included.
static func marker_types() -> PackedStringArray:
	if _marker_types.is_empty():
		_marker_types = MARKER_TYPES + WorldPacks.list("object_types") + WorldPacks.list("decor_types")
	return _marker_types


static func is_decor(type: String) -> bool:
	return DECOR_TYPES.has(type) or WorldPacks.list("decor_types").has(type)


## Every solid decor type, the packs' included.
static func solid_decor() -> PackedStringArray:
	return WorldPacks.list("solid_decor", SOLID_DECOR)


## How this level's ground, walls and sky are built: a core theme, or a pack theme's base.
func base_theme() -> String:
	var t: Variant = WorldPacks.dict("themes").get(theme)
	return str((t as Dictionary).get("base", "forest")) if t is Dictionary else theme


static func load_level(level_id: String) -> LevelLayout:
	return parse(Db.level(level_id))


static func parse(d: Dictionary) -> LevelLayout:
	var l := LevelLayout.new()
	l.id = str(d.get("id", ""))
	l.name = str(d.get("name", l.id))
	l.cell = _num(d.get("cell"), 2.0)
	l.kill_y = _num(d.get("kill_y"), -10.0)
	var er: Variant = d.get("extras_required", true)
	l.extras_required = er if er is bool else true
	var hr: Variant = d.get("hints_required", false)
	l.hints_required = hr if hr is bool else false
	l.objective = str(d.get("objective", ""))
	l.data = d
	l.theme = str(d.get("theme", "dev"))
	if not THEMES.has(l.theme) and not WorldPacks.dict("themes").has(l.theme):
		l.errors.append("unknown theme '%s'" % l.theme)
		l.theme = "dev"
	l.mood = str(d.get("mood", ""))
	if l.mood != "" and not Moods.has_mood(l.mood):
		l.errors.append("unknown mood '%s'" % l.mood)
		l.mood = ""
	var sky: Variant = d.get("open_sky", false)
	l.open_sky = sky if sky is bool else false
	var sd: Variant = d.get("seed")
	l.scatter_seed = int(sd) if (sd is int or sd is float) else hash(l.id)
	if l.cell <= 0.0:
		l.errors.append("cell must be positive, got %s" % l.cell)
		l.cell = 2.0
	l.heightmap = str(d.get("heightmap", ""))
	if not l.heightmap.is_empty() and not HeightField.file_exists(l.heightmap):
		l.errors.append("heightmap '%s' not found" % l.heightmap)
	var legend: Dictionary = _resolve_legend(l, d.get("legend"))
	l._parse_grid(d.get("grid"), legend)
	l._parse_path(d.get("path"))
	l._parse_markers(d.get("markers"))
	l._parse_links(d.get("links"))
	return l


static func _num(v: Variant, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	return fallback


## Maps each legend character to a resolved cell ({} for void) and reports bad entries once.
static func _resolve_legend(l: LevelLayout, raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if raw == null:
		l.errors.append("legend is missing")
		return out
	if not raw is Dictionary:
		l.errors.append("legend must be an object")
		return out
	var legend: Dictionary = raw
	for key in legend:
		var ch: String = str(key)
		var entry: Variant = legend[key]
		if entry == null:
			out[ch] = {}
			continue
		if not entry is Dictionary:
			l.errors.append("legend '%s' must be an object or null" % ch)
			out[ch] = {}
			continue
		var e: Dictionary = entry
		var piece: String = str(e.get("piece", ""))
		if not PIECES.has(piece):
			l.errors.append("legend '%s' has unknown piece '%s'" % [ch, piece])
			out[ch] = {}
			continue
		if piece == "void":
			out[ch] = {}
			continue
		var dir: String = str(e.get("dir", ""))
		if not DIRS.has(dir):
			l.errors.append("legend '%s' has bad dir '%s'" % [ch, dir])
			dir = ""
		var h_val: Variant = e.get("h", 0)
		var h: int = 0
		if h_val is float or h_val is int:
			h = int(h_val)
		else:
			l.errors.append("legend '%s' has non-numeric h" % ch)
		var cell_dict: Dictionary = {"piece": piece, "h": h, "dir": dir}
		if bool(e.get("path", false)):
			cell_dict["path"] = true
		if piece == "ladder":
			# A ladder climbs `h` levels starting at `base` (default 0).
			var base_val: Variant = e.get("base", 0)
			if base_val is float or base_val is int:
				cell_dict["base"] = int(base_val)
			else:
				l.errors.append("legend '%s' has non-numeric base" % ch)
				cell_dict["base"] = 0
		out[ch] = cell_dict
	return out


func _parse_grid(raw: Variant, legend: Dictionary) -> void:
	if raw == null:
		errors.append("grid is missing")
		return
	if not raw is Array:
		errors.append("grid must be an array of strings")
		return
	var rows: Array = raw
	depth = rows.size()
	for r in rows.size():
		var cells_row: Array = []
		if not rows[r] is String:
			errors.append("grid row %d must be a string" % r)
			_cells.append(cells_row)
			continue
		var line: String = rows[r]
		for c in line.length():
			var ch: String = line[c]
			if legend.has(ch):
				cells_row.append((legend[ch] as Dictionary).duplicate())
			else:
				errors.append("unknown legend char '%s' at row %d, col %d" % [ch, r, c])
				cells_row.append({})
		width = maxi(width, cells_row.size())
		_cells.append(cells_row)


## Level key `path`: [[col, row], ...] cells drawn in the path colour (forest theme).
func _parse_path(raw: Variant) -> void:
	if raw == null:
		return
	if not raw is Array:
		errors.append("path must be an array of [col, row]")
		return
	for p in (raw as Array):
		if not (p is Array and (p as Array).size() == 2):
			errors.append("path entry %s must be [col, row]" % str(p))
			continue
		var col := int(p[0])
		var row := int(p[1])
		if row < 0 or row >= _cells.size() or col < 0 or col >= (_cells[row] as Array).size():
			errors.append("path cell [%d, %d] is outside the grid" % [col, row])
			continue
		var c: Dictionary = (_cells[row] as Array)[col]
		if not c.is_empty():
			c["path"] = true


func _parse_markers(raw: Variant) -> void:
	if raw == null:
		return
	if not raw is Array:
		errors.append("markers must be an array")
		return
	var seen: Dictionary = {}
	var index: int = 0
	for item in raw:
		index += 1
		if not item is Dictionary:
			errors.append("marker #%d must be an object" % index)
			continue
		var m: Dictionary = item
		var mid: String = str(m.get("id", ""))
		if mid.is_empty():
			errors.append("marker #%d has no id" % index)
			continue
		if seen.has(mid):
			errors.append("duplicate marker id '%s'" % mid)
			continue
		seen[mid] = true
		var mtype: String = str(m.get("type", ""))
		if not marker_types().has(mtype):
			errors.append("marker '%s' has unknown type '%s'" % [mid, mtype])
		var at: Variant = m.get("at")
		if not (at is Array and (at as Array).size() == 2
				and ((at as Array)[0] is float or (at as Array)[0] is int)
				and ((at as Array)[1] is float or (at as Array)[1] is int)):
			errors.append("marker '%s' needs at: [col, row]" % mid)
		else:
			var col: int = int(floorf(float((at as Array)[0])))
			var row: int = int(floorf(float((at as Array)[1])))
			if col < 0 or row < 0 or col >= width or row >= depth:
				errors.append("marker '%s' at [%d, %d] is outside the grid" % [mid, col, row])
		_markers.append(m)


func _parse_links(raw: Variant) -> void:
	if raw == null:
		return
	if not raw is Array:
		errors.append("links must be an array")
		return
	for pair in raw:
		if pair is Array and (pair as Array).size() == 2:
			links.append(pair)
		else:
			errors.append("link %s must be [from_id, to_id]" % str(pair))


## {piece, h, dir} for the cell, or {} for void and anything out of bounds (ragged rows too).
func cell_at(col: int, row: int) -> Dictionary:
	if row < 0 or row >= _cells.size():
		return {}
	var cells_row: Array = _cells[row]
	if col < 0 or col >= cells_row.size():
		return {}
	return (cells_row[col] as Dictionary).duplicate()


func is_walkable(col: int, row: int) -> bool:
	var c: Dictionary = cell_at(col, row)
	return not c.is_empty() and WALKABLE.has(str(c.piece))


## Top (m) of wall cell (col, row) for collision and line of sight: WALL_HEIGHT plus the highest
## surface among its 8 walkable neighbours (a ramp counts its top, h + 1; a ladder its top,
## base + h), so a hero on a raised floor can't jump onto the wall (jump apex ~1.33 m).
## LevelBuilder sizes the wall's collision box with it and PuzzleSolver uses it for sight lines;
## the wall's visuals stay WALL_HEIGHT.
func wall_top(col: int, row: int) -> float:
	var top := 0
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dz == 0:
				continue
			if not is_walkable(col + dx, row + dz):
				continue
			var c: Dictionary = cell_at(col + dx, row + dz)
			var h := int(c.get("h", 0))
			match str(c.get("piece", "")):
				"ramp":
					h += 1
				"ladder":
					h += int(c.get("base", 0))
			top = maxi(top, h)
	return WALL_HEIGHT + float(top)


## Centre of a cell in world space. A negative `h` means "the floor height of that cell".
func world_pos(col: float, row: float, h: float = -1.0) -> Vector3:
	var y: float = h
	if h < 0.0:
		var c: Dictionary = cell_at(int(floorf(col)), int(floorf(row)))
		y = float(c.get("h", 0))
	return Vector3((col + 0.5) * cell, y * 1.0, (row + 0.5) * cell)


## Every marker, whatever its type.
func all_markers() -> Array:
	return _markers


func markers_of(type: String) -> Array:
	var out: Array = []
	for m in _markers:
		if str((m as Dictionary).get("type", "")) == type:
			out.append(m)
	return out


func marker(marker_id: String) -> Dictionary:
	for m in _markers:
		if str((m as Dictionary).get("id", "")) == marker_id:
			return m
	return {}
