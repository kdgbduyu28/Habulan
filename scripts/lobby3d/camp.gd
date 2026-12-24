class_name Camp
extends Node3D
## The homepage's clearing: a small forest layout made in code and drawn by the levels' own
## LevelBuilder, WorldSky and Ambience, so home looks like the places you leave it for. The fire
## (Campfire, added by the lobby) burns at the origin. Scenery only: colliders and the navmesh are
## dropped after building.
##
## The layout is not in data/levels on purpose: the campaign, solver and tests list that folder.

const WIDTH := 21
const DEPTH := 18
const CELL := 2.0
## Grid cell whose centre is the world origin (the fire).
const FIRE_CELL := Vector2i(10, 9)
const CLEARING := 4.3
const MOOD := "blood_moon"
## Changes to the mood for home: a low moon in the gap above the trail, a softer key light so the
## fire leads, greener ground, and fireflies.
const MOOD_CHANGES := {
	"moon_yaw": 11.5, "moon_up": 7.0, "moon_size": 0.09, "cover": 0.42, "stars": 0.9,
	"grass_a": "#2f4a3a", "grass_b": "#486242", "dirt": "#66593f", "tint": "#fff0e4",
	"light": "#ffcba8", "ambient": "#584c70", "light_energy": 0.8, "light_yaw": 238.0, "light_up": 48.0,
	"ambient_energy": 1.15, "fireflies": 16, "leaves": 10, "eyes": 9,
}

var layout: LevelLayout
var mood: Dictionary = {}
var world: Node3D
var ambience: Ambience


func _init() -> void:
	name = "Camp"


func _ready() -> void:
	mood = Moods.get_mood(MOOD, "forest").duplicate()
	mood.merge(MOOD_CHANGES, true)
	if Ending.is_over(Game.save):  # the story is told: morning at last
		mood.merge(Ending.CAMP_MOOD, true)
		Ending.dress_camp(self)
	for n in WorldSky.build(mood):
		add_child(n)
	layout = LevelLayout.parse(layout_data())
	world = LevelBuilder.build(layout)
	var origin := -layout.world_pos(FIRE_CELL.x, FIRE_CELL.y, 0.0)
	_strip(world)
	_shift_ground(world, Vector2(origin.x, origin.z))
	world.position = origin
	add_child(world)
	# Ambience works in the layout's coordinates, so it lives under the shifted world and follows
	# a still point at the fire.
	var fire := Node3D.new()
	fire.name = "FirePoint"
	fire.position = -origin
	world.add_child(fire)
	ambience = Ambience.new()
	ambience.name = "Ambience"
	ambience.setup(layout, mood, fire)
	world.add_child(ambience)


## The clearing as a level dictionary (LevelLayout.parse).
static func layout_data() -> Dictionary:
	var grid: Array[String] = []
	for row in DEPTH:
		var line := ""
		for col in WIDTH:
			line += _cell_char(col - FIRE_CELL.x, row - FIRE_CELL.y)
		grid.append(line)
	return {
		"id": "camp", "name": "Camp", "cell": CELL, "theme": "forest", "mood": MOOD, "seed": 2207,
		"extras_required": false,
		"legend": {
			"#": {"piece": "wall"}, ".": {"piece": "floor"}, ":": {"piece": "floor", "path": true},
		},
		"grid": grid,
		"height_image": _hills(grid),
		"markers": _markers(),
	}


## The cell `dx`, `dz` cells from the fire: worn earth where people walk, grass round it, forest
## beyond. The camera's side (south) stays open.
static func _cell_char(dx: int, dz: int) -> String:
	var d := Vector2(dx, dz).length()
	if d <= 1.5 or (dx == 2 and dz >= -2 and dz <= 0):
		return ":"
	if dz < 0 and dx == _trail_dx(dz):
		return ":"
	if (dx == 3 or dx == 4) and (dz == -4 or dz == -3):
		return "#"  # the balete stands here
	if d <= CLEARING:
		return "."
	if dz >= 0 and dx >= -5 and dx <= 4 and dz <= 6:
		return "."
	# Yards in front of the hut and the balete, so no tree hides them.
	if (dz == -4 and dx >= -4 and dx <= 2) or (dx >= 3 and dx <= 5 and dz >= -2 and dz <= 1):
		return "."
	# The gap the moon hangs in.
	if dz < -4 and absi(dx - _trail_dx(dz)) <= 1:
		return "."
	return "#"


## The trail north, bending a little east.
static func _trail_dx(dz: int) -> int:
	return 1 if dz > -6 else 2


static func _markers() -> Array:
	var out: Array = []
	var add := func(type: String, dx: int, dz: int, more := {}) -> void:
		var m := {"id": "%s_%d" % [type, out.size()], "type": type, "at": [FIRE_CELL.x + dx, FIRE_CELL.y + dz]}
		m.merge(more)
		out.append(m)
	# "start" builds nothing and keeps the grass off its cell: the fire and the seats.
	for at: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(2, -1), Vector2i(1, -2)]:
		add.call("start", at.x, at.y)
	add.call("hut", -3, -6, {"size": 2, "facing": 20})
	add.call("balete", 3, -4, {"size": 2})
	add.call("bunting", 1, -3, {"facing": -6})
	add.call("lantern", -2, -4)
	add.call("lantern", 2, -4)
	add.call("rock", -3, -2)
	add.call("rock", 4, 1)
	add.call("log", -3, 1)
	add.call("fence", 0, -5, {"facing": 8})
	return out


## Hills behind the tree line, rising with distance (HeightField pixels; walkable corners stay 0).
static func _hills(grid: Array[String]) -> Image:
	var img := Image.create(WIDTH, DEPTH, false, Image.FORMAT_RF)
	for row in DEPTH:
		for col in WIDTH:
			var out := Vector2(col - FIRE_CELL.x, row - FIRE_CELL.y).length() - CLEARING
			var h := clampf(out / 6.0, 0.0, 1.0) * 0.5 if grid[row][col] == "#" else 0.0
			img.set_pixel(col, row, Color(h, 0.0, 0.0))
	return img


## Nothing walks here: drop the colliders, the empty navmesh and the markers.
static func _strip(root: Node3D) -> void:
	var drop: Array[Node] = root.find_children("*", "StaticBody3D", true, false)
	for path in ["Nav", "Markers", "Objects"]:
		drop.append(root.get_node(path))
	for n in drop:
		n.get_parent().remove_child(n)
		n.free()


## The ground shader reads its trail mask by world position; tell it where the grid starts.
static func _shift_ground(root: Node3D, origin: Vector2) -> void:
	for n in root.get_node("Geometry").get_children():
		if n is GeometryInstance3D:
			var m := (n as GeometryInstance3D).material_override as ShaderMaterial
			if m != null and m.shader == GroundLook.GROUND:
				m.set_shader_parameter("mask_origin", origin)
