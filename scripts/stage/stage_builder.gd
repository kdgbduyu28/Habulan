class_name StageBuilder
extends RefCounted
## Builds a stage's static geometry from a StageLayout: solid ground spans, one-way
## platforms (group "one_way") and the end marker. All art is PlaceholderArt polygons.

const PLATFORM_THICKNESS := 24.0
const GROUND_DEPTH := 400.0


## Returns a Node2D holding every ground span, platform and the end marker.
static func build(layout: StageLayout) -> Node2D:
	var root := Node2D.new()
	root.name = "World"
	for g in layout.ground:
		root.add_child(_ground(g))
	for p in layout.platforms:
		root.add_child(_platform(p))
	if layout.boss == "":   # boss stages end with the fight, not a flag
		var top := layout.ground_top(layout.end_x)
		var flag := PlaceholderArt.end_marker()
		flag.name = "EndMarker"
		flag.position = Vector2(layout.end_x, top if top != INF else 600.0)
		root.add_child(flag)
	return root


static func _ground(g: Vector3) -> StaticBody2D:
	var width := g.y - g.x
	var body := StaticBody2D.new()
	body.name = "Ground"
	body.collision_layer = 1 << 0
	body.collision_mask = 0
	body.position = Vector2(g.x, g.z)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, GROUND_DEPTH)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(width * 0.5, GROUND_DEPTH * 0.5)
	body.add_child(cs)
	body.add_child(PlaceholderArt.ground_visual(width))
	return body


## p = (x, top_y, width)
static func _platform(p: Vector3) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Platform"
	body.collision_layer = 1 << 0
	body.collision_mask = 0
	body.position = Vector2(p.x, p.y)
	body.add_to_group("one_way")
	var shape := RectangleShape2D.new()
	shape.size = Vector2(p.z, PLATFORM_THICKNESS)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(p.z * 0.5, PLATFORM_THICKNESS * 0.5)
	cs.one_way_collision = true
	body.add_child(cs)
	body.add_child(PlaceholderArt.platform_visual(p.z, PLATFORM_THICKNESS))
	return body
