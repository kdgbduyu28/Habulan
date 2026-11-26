class_name PlaceholderArt
extends RefCounted
## Flat-colour stand-in art in the moonlit purple / forest green palette. Static helpers:
## `draw_*` take the CanvasItem that is inside its _draw(); the others build nodes.
## Later tasks add villager, pickup, crown and portrait helpers here.

const SKY_TOP := Color("#1b1030")
const SKY_BOTTOM := Color("#3b1f5c")
const HILLS_FAR := Color("#2a1846")
const HILLS_MID := Color("#1c3326")
const TREES := Color("#1f3a2a")
const TREES_NEAR := Color("#16291e")
const GROUND_TOP := Color("#3f6b3a")
const GROUND_BODY := Color("#2b2233")
const PLATFORM := Color("#6b4a2b")
const PLATFORM_TOP := Color("#8a6a3f")
const MOON := Color("#f2e9c9")
const GOLD := Color("#e0a54a")

const BOTTOM_Y := 1000.0  # silhouettes and ground fill down to here


static func poly(points: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	return p


static func rect(x: float, y: float, w: float, h: float, color: Color) -> Polygon2D:
	return poly(PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), color)


## Rolling hills: a jagged ridge between min_h and max_h above base_y, filled downward.
static func draw_hills(c: CanvasItem, width: float, base_y: float, color: Color, seed_v: int,
		min_h: float, max_h: float, step: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= width + step:
		pts.append(Vector2(x, base_y - rng.randf_range(min_h, max_h)))
		x += step
	pts.append(Vector2(x, BOTTOM_Y))
	pts.append(Vector2(0, BOTTOM_Y))
	c.draw_colored_polygon(pts, color)


## A row of pine-like trees (trunk + two stacked triangles) standing on base_y.
static func draw_trees(c: CanvasItem, width: float, base_y: float, color: Color, seed_v: int,
		min_h: float, max_h: float, gap: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var x := 0.0
	while x < width:
		var h := rng.randf_range(min_h, max_h)
		var w := h * 0.42
		c.draw_rect(Rect2(x - w * 0.07, base_y - h * 0.18, w * 0.14, h * 0.18 + 400.0), color)
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(x - w * 0.5, base_y - h * 0.15), Vector2(x, base_y - h * 0.68),
			Vector2(x + w * 0.5, base_y - h * 0.15)]), color)
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(x - w * 0.38, base_y - h * 0.5), Vector2(x, base_y - h),
			Vector2(x + w * 0.38, base_y - h * 0.5)]), color)
		x += rng.randf_range(gap * 0.6, gap * 1.4)


static func draw_sky(c: CanvasItem, size: Vector2) -> void:
	var cols := PackedColorArray([SKY_TOP, SKY_TOP, SKY_BOTTOM, SKY_BOTTOM])
	c.draw_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)]), cols)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 60:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y * 0.55)
		c.draw_circle(p, rng.randf_range(0.8, 1.8), Color(1, 1, 1, rng.randf_range(0.25, 0.7)))


static func draw_moon(c: CanvasItem, center: Vector2, radius: float) -> void:
	c.draw_circle(center, radius * 1.9, Color(MOON, 0.06))
	c.draw_circle(center, radius * 1.4, Color(MOON, 0.1))
	c.draw_circle(center, radius, MOON)
	c.draw_circle(center + Vector2(-radius * 0.3, -radius * 0.1), radius * 0.2, Color("#d9cfae"))
	c.draw_circle(center + Vector2(radius * 0.25, radius * 0.3), radius * 0.14, Color("#d9cfae"))


## Ground span: grass strip over a dark body, local origin at (x0, top).
static func ground_visual(width: float) -> Node2D:
	var n := Node2D.new()
	n.add_child(rect(0, 0, width, BOTTOM_Y, GROUND_BODY))
	n.add_child(rect(0, 0, width, 14, GROUND_TOP))
	return n


## One-way platform visual, local origin at its top-left.
static func platform_visual(width: float, thickness: float) -> Node2D:
	var n := Node2D.new()
	n.add_child(rect(0, 0, width, thickness, PLATFORM))
	n.add_child(rect(0, 0, width, 6, PLATFORM_TOP))
	return n


## Goal flag standing on base_y at the node's origin.
static func end_marker() -> Node2D:
	var n := Node2D.new()
	n.add_child(rect(-4, -220, 8, 220, Color("#d8d0c0")))
	n.add_child(poly(PackedVector2Array([
		Vector2(4, -220), Vector2(90, -190), Vector2(4, -160)]), GOLD))
	n.add_child(rect(-26, -10, 52, 10, PLATFORM))
	return n


## Projectile stand-in, centred on the canvas origin, facing +x. texture_id: tsinelas, marble,
## card, top, garlic (anything else = a plain glowing dot). radius is the hit radius.
static func draw_projectile(c: CanvasItem, texture_id: String, radius: float) -> void:
	var r := radius
	match texture_id:
		"tsinelas":
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(Vector2(cos(a) * r * 1.5, sin(a) * r * 0.8))
			c.draw_colored_polygon(pts, Color("#d94a3d"))
			c.draw_line(Vector2(-r * 0.2, -r * 0.7), Vector2(r * 0.7, 0), Color("#f2e9c9"), 3.0)
			c.draw_line(Vector2(-r * 0.2, r * 0.7), Vector2(r * 0.7, 0), Color("#f2e9c9"), 3.0)
		"marble":
			c.draw_circle(Vector2.ZERO, r, Color("#3fb6d9"))
			c.draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, Color("#1d6e8c"), 2.0)
			c.draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.3, Color(1, 1, 1, 0.8))
		"card":
			c.draw_rect(Rect2(-r * 0.7, -r, r * 1.4, r * 2.0), Color("#f2e9c9"))
			c.draw_rect(Rect2(-r * 0.7, -r, r * 1.4, r * 2.0), Color("#e0a54a"), false, 2.0)
			c.draw_circle(Vector2.ZERO, r * 0.35, Color("#c0392b"))
		"top":
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(-r, -r * 0.2), Vector2(0, -r), Vector2(r, -r * 0.2), Vector2(0, r * 1.1)]),
				Color("#e0a54a"))
			c.draw_rect(Rect2(-r, -r * 0.35, r * 2.0, r * 0.3), Color("#c0392b"))
			c.draw_circle(Vector2(0, -r), r * 0.2, Color("#f2e9c9"))
		"garlic":
			c.draw_circle(Vector2.ZERO, r * 1.8, Color(0.9, 1.0, 0.8, 0.18))
			c.draw_circle(Vector2.ZERO, r * 1.3, Color(0.9, 1.0, 0.8, 0.25))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(r * 1.3, 0), Vector2(r * 0.4, -r * 0.8), Vector2(-r * 0.7, -r),
				Vector2(-r, 0), Vector2(-r * 0.7, r), Vector2(r * 0.4, r * 0.8)]),
				Color("#f5f1de"))
			c.draw_line(Vector2(-r * 0.6, -r * 0.7), Vector2(r * 0.4, 0), Color("#d8d0b0"), 2.0)
			c.draw_line(Vector2(-r * 0.6, r * 0.7), Vector2(r * 0.4, 0), Color("#d8d0b0"), 2.0)
		_:
			c.draw_circle(Vector2.ZERO, r * 1.4, Color(1, 1, 0.7, 0.3))
			c.draw_circle(Vector2.ZERO, r, Color(1, 1, 0.7))


## Pickup stand-in centred on the origin. kind: coin, food, special, crystal, power_rapid,
## power_spread, power_heavy (anything else = a plain white dot).
static func draw_pickup(c: CanvasItem, kind: String, r := 16.0) -> void:
	match kind:
		"coin":
			c.draw_circle(Vector2.ZERO, r, Color("#c98a1c"))
			c.draw_circle(Vector2.ZERO, r * 0.82, GOLD)
			c.draw_arc(Vector2.ZERO, r * 0.5, 0.0, TAU, 16, Color("#a8700f"), 2.0)
			c.draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.18, Color(1, 1, 1, 0.7))
		"food":
			# a rice bowl with a drumstick-ish dome
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(-r, -r * 0.1), Vector2(r, -r * 0.1), Vector2(r * 0.6, r * 0.8),
				Vector2(-r * 0.6, r * 0.8)]), Color("#b5532b"))
			c.draw_circle(Vector2(0, -r * 0.1), r * 0.9, Color("#f5f1de"))
			c.draw_rect(Rect2(-r, -r * 0.1, r * 2.0, r * 0.18), Color("#b5532b"))
		"special":
			c.draw_circle(Vector2.ZERO, r, Color("#5b3a8c"))
			c.draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color("#b890f0"), 3.0)
			var star := PackedVector2Array()
			for i in 10:
				var rr := r * (0.7 if i % 2 == 0 else 0.3)
				var a := -PI * 0.5 + TAU * float(i) / 10.0
				star.append(Vector2(cos(a), sin(a)) * rr)
			c.draw_colored_polygon(star, Color("#ffe27a"))
		"crystal":
			c.draw_circle(Vector2.ZERO, r * 1.4, Color(0.5, 0.9, 1.0, 0.18))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(0, -r * 1.2), Vector2(r * 0.8, 0), Vector2(0, r * 1.2),
				Vector2(-r * 0.8, 0)]), Color("#59d6ff"))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(0, -r * 1.2), Vector2(r * 0.8, 0), Vector2(0, r * 0.1)]), Color("#b8f0ff"))
		"power_rapid", "power_spread", "power_heavy":
			var col := {"power_rapid": Color("#ffcf4a"), "power_spread": Color("#4ad0a0"),
				"power_heavy": Color("#e0604a")}[kind] as Color
			c.draw_circle(Vector2.ZERO, r * 1.05, Color("#1b1214"))
			c.draw_circle(Vector2.ZERO, r * 0.9, col)
			var f := UiKit.font()
			var letter: String = {"power_rapid": "R", "power_spread": "S", "power_heavy": "H"}[kind]
			if f != null:
				var fs := int(r * 1.2)
				var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				c.draw_string(f, Vector2(-w * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT,
					-1, fs, Color("#1b1214"))
		_:
			c.draw_circle(Vector2.ZERO, r * 0.6, Color.WHITE)


## A villager standing on the origin (feet): tied up with a rope when `freed` is false.
static func draw_villager(c: CanvasItem, freed: bool, t := 0.0) -> void:
	var skin := Color("#d9a877")
	var shirt := Color("#4a8fb5")
	var bob := sin(t * 8.0) * 3.0 if freed else 0.0
	c.draw_rect(Rect2(-14, -52 + bob, 28, 38), shirt)                  # torso
	c.draw_rect(Rect2(-12, -16, 10, 16), Color("#3a2a2c"))             # legs
	c.draw_rect(Rect2(2, -16, 10, 16), Color("#3a2a2c"))
	c.draw_circle(Vector2(0, -66 + bob), 14, skin)                      # head
	c.draw_rect(Rect2(-14, -80 + bob, 28, 8), Color("#2a1d1f"))        # hair
	if freed:
		c.draw_line(Vector2(-14, -48 + bob), Vector2(-26, -70 + bob), skin, 5.0)  # waving arm
		c.draw_line(Vector2(14, -48 + bob), Vector2(26, -70 + bob), skin, 5.0)
	else:
		c.draw_line(Vector2(-16, -44), Vector2(16, -44), Color("#c9a45a"), 6.0)    # rope
		c.draw_line(Vector2(-16, -30), Vector2(16, -30), Color("#c9a45a"), 6.0)
		c.draw_rect(Rect2(-6, -62, 12, 5), Color("#e8dcc0"))                       # gag
		c.draw_circle(Vector2(-5, -68), 2.0, Color("#1b1214"))
		c.draw_circle(Vector2(5, -68), 2.0, Color("#1b1214"))


## Lantern checkpoint post standing on the origin; lit = warm glow.
static func draw_lantern(c: CanvasItem, lit: bool) -> void:
	c.draw_rect(Rect2(-4, -150, 8, 150), Color("#4a3a2c"))
	c.draw_rect(Rect2(-4, -150, 40, 6), Color("#4a3a2c"))
	var top := Vector2(32, -118)
	if lit:
		c.draw_circle(top, 70.0, Color(1.0, 0.8, 0.35, 0.10))
		c.draw_circle(top, 42.0, Color(1.0, 0.8, 0.35, 0.18))
	c.draw_rect(Rect2(top.x - 12, top.y - 6, 24, 34), Color("#e8c46a") if lit else Color("#5a5048"))
	c.draw_rect(Rect2(top.x - 14, top.y - 10, 28, 6), Color("#2a1d1f"))
	c.draw_rect(Rect2(top.x - 14, top.y + 28, 28, 6), Color("#2a1d1f"))
	if lit:
		c.draw_circle(top + Vector2(0, 10), 7.0, Color("#fff6d0"))


## Gold crown, centred on x = 0 with its base on y = 0 (points up). w is the base width.
static func draw_crown(c: CanvasItem, w := 60.0) -> void:
	var h := w * 0.55
	var pts := PackedVector2Array([
		Vector2(-w * 0.5, 0.0), Vector2(-w * 0.5, -h * 0.55), Vector2(-w * 0.25, -h * 0.25),
		Vector2(0.0, -h), Vector2(w * 0.25, -h * 0.25), Vector2(w * 0.5, -h * 0.55),
		Vector2(w * 0.5, 0.0)])
	c.draw_colored_polygon(pts, GOLD)
	c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#7a5314"), 2.0)
	for p in [Vector2(-w * 0.5, -h * 0.55), Vector2(0.0, -h), Vector2(w * 0.5, -h * 0.55)]:
		c.draw_circle(p, w * 0.06, Color("#ff5a7a"))


## Reward chest centred on x = 0 with its base on y = 0.
static func draw_chest(c: CanvasItem, open := false) -> void:
	c.draw_rect(Rect2(-34, -40, 68, 40), Color("#7a4a22"))
	c.draw_rect(Rect2(-34, -40, 68, 40), Color("#3b2410"), false, 3.0)
	if open:
		c.draw_rect(Rect2(-34, -66, 68, 22), Color("#8a5a2b"))
	else:
		c.draw_rect(Rect2(-34, -56, 68, 18), Color("#8a5a2b"))
	c.draw_rect(Rect2(-6, -34, 12, 14), GOLD)
	if open:
		c.draw_circle(Vector2(0, -52), 10.0, GOLD)
