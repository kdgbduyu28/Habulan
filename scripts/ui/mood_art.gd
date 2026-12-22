class_name MoodArt
extends Control
## A small picture of a level, painted from its mood's sky colours: sky, moon, mountains and a
## line of trees (or the shrine's pillars). `dim` darkens it for a level that isn't open.

var mood: Dictionary = {}
var shrine := false
var burrow := false
var dim := 0.0
var shape_seed := 0


static func make(level_id: String, p_dim := 0.0) -> MoodArt:
	var a := MoodArt.new()
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.clip_contents = true
	a.dim = p_dim
	a.shape_seed = level_id.hash()
	var layout := LevelLayout.parse(Db.level(level_id)) if Db.level_exists(level_id) else null
	a.mood = Moods.of(layout)
	a.shrine = layout != null and layout.theme == "shrine"
	a.burrow = layout != null and layout.theme == "burrow"
	return a


func _c(key: String) -> Color:
	var c := Moods.color(mood, key) if not mood.is_empty() else UiKit.PANEL_LIGHT.darkened(0.2)
	return c.darkened(dim)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if mood.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), _c(""))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	_band(0.0, h * 0.4, _c("zenith"), _c("mid"))
	_band(h * 0.4, h * 0.8, _c("mid"), _c("horizon"))
	draw_rect(Rect2(0.0, h * 0.8, w, h * 0.2), _c("horizon"))
	if burrow:
		_cave(rng)
		return
	for i in int(float(mood.stars) * 22.0):
		draw_circle(Vector2(rng.randf() * w, rng.randf() * h * 0.45), rng.randf_range(0.6, 1.4),
				Color(1, 1, 1, 0.65 * (1.0 - dim)))
	var moon := Vector2(w * rng.randf_range(0.58, 0.72), h * 0.34)
	var r := h * float(mood.moon_size) * 1.7
	for i in 3:
		draw_circle(moon, r * (2.2 - i * 0.4), Color(_c("moon"), 0.08))
	draw_circle(moon, r, _c("moon"), true, -1.0, true)
	_ridge(h * 0.62, h * 0.14, 5, _c("mountain").lerp(_c("horizon"), 0.35), rng)
	_ridge(h * 0.72, h * 0.1, 8, _c("mountain"), rng)
	var near := _c("mountain").darkened(0.55)
	if shrine:
		_pillars(near, rng)
	else:
		_trees(near, rng)
	draw_rect(Rect2(0.0, h * 0.9, w, h * 0.1), near)


## Underground: hanging roots, glowing mushrooms and motes instead of a sky.
func _cave(rng: RandomNumberGenerator) -> void:
	var near := _c("mountain").darkened(0.55)
	var glow := _c("moon")
	_ridge(size.y * 0.74, size.y * 0.2, 6, _c("mountain"), rng)
	draw_rect(Rect2(0.0, 0.0, size.x, size.y * 0.12), near)
	for i in 14:
		var x := size.x * (float(i) + rng.randf()) / 14.0
		var tip := size.y * rng.randf_range(0.18, 0.42)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5.0, size.y * 0.1), Vector2(x + 5.0, size.y * 0.1),
				Vector2(x + rng.randf_range(-6.0, 6.0), tip)]), near)
	for i in 5:
		var at := Vector2(size.x * (float(i) + rng.randf_range(0.2, 0.8)) / 5.0, size.y * 0.92)
		var tall := size.y * rng.randf_range(0.16, 0.36)
		var cap := tall * 0.62
		draw_line(at, at - Vector2(0.0, tall), glow.lerp(near, 0.5), maxf(2.0, tall * 0.16))
		draw_circle(at - Vector2(0.0, tall), cap * 1.5, Color(glow, 0.1))
		var pts := PackedVector2Array()
		for k in 11:
			var a := PI * float(k) / 10.0
			pts.append(at - Vector2(cos(a) * cap, tall + sin(a) * cap * 0.75))
		draw_colored_polygon(pts, glow.lerp(near, 0.15))
	for i in 16:
		draw_circle(Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.3, 0.88)), rng.randf_range(0.8, 1.8), Color(glow, 0.7))
	draw_rect(Rect2(0.0, size.y * 0.9, size.x, size.y * 0.1), near)


func _band(y0: float, y1: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
			PackedColorArray([a, a, b, b]))


func _ridge(base: float, height: float, peaks: int, color: Color, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array([Vector2(0, size.y)])
	for i in peaks * 2 + 1:
		var up := height * rng.randf_range(0.5, 1.0) if i % 2 == 1 else 0.0
		pts.append(Vector2(size.x * float(i) / float(peaks * 2), base - up))
	pts.append(Vector2(size.x, size.y))
	draw_colored_polygon(pts, color)


func _trees(color: Color, rng: RandomNumberGenerator) -> void:
	var x := -6.0
	while x < size.x + 10.0:
		var tall := size.y * rng.randf_range(0.2, 0.42)
		var half := tall * 0.26
		var foot := size.y * 0.92
		for k in 3:
			var y := foot - tall * (0.12 + 0.26 * k)
			var span := half * (1.0 - 0.24 * k)
			draw_colored_polygon(PackedVector2Array([Vector2(x - span, y), Vector2(x + span, y),
					Vector2(x, y - tall * 0.4)]), color)
		draw_rect(Rect2(x - 2.0, foot - tall * 0.15, 4.0, tall * 0.15), color)
		x += rng.randf_range(16.0, 38.0)


func _pillars(color: Color, rng: RandomNumberGenerator) -> void:
	var step := size.x / 7.0
	for i in 8:
		var tall := size.y * (0.5 if i % 2 == 0 else rng.randf_range(0.2, 0.42))
		var x := step * i - 9.0
		draw_rect(Rect2(x, size.y * 0.92 - tall, 18.0, tall), color)
		draw_rect(Rect2(x - 4.0, size.y * 0.92 - tall, 26.0, 6.0), color)
