class_name LobbyArt
extends RefCounted
## Lobby art lookups (PNGs written by tools/cut_sprites.gd, null when not cut yet) and
## small _draw helpers (stars, locks, NPC faces) for flat placeholder art.

const SPRITES := "res://assets/sprites/"

static var _cache := {}


static func texture(path: String) -> Texture2D:
	if not _cache.has(path):
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		_cache[path] = tex
	return _cache[path]


## The large campfire pose of a hero, or null.
static func pose(hero_id: String) -> Texture2D:
	return texture("%slobby/%s.png" % [SPRITES, hero_id])


## The determined-expression face crop of a hero, or null.
static func face(hero_id: String) -> Texture2D:
	return texture("%sfaces/%s.png" % [SPRITES, hero_id])


## A stage card picture (assets/sprites/stages/<id>.png), or null.
static func stage_thumb(stage_id: String) -> Texture2D:
	return texture("%sstages/%s.png" % [SPRITES, stage_id])


## An ability icon ("shoot", "skill", "special") of a hero, or null.
static func ability_icon(hero_id: String, ability: String) -> Texture2D:
	return texture("%sicons/%s_%s.png" % [SPRITES, hero_id, ability])


## A face image control: the cut face when present, else the initial-in-a-circle portrait.
static func face_control(hero_id: String, px: int) -> Control:
	var tex := face(hero_id)
	if tex == null:
		return UiKit.portrait(hero_id, px)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func draw_star(c: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(a), sin(a)) * rad)
	c.draw_colored_polygon(pts, color)
	var outline := pts.duplicate()
	outline.append(pts[0])
	c.draw_polyline(outline, Color(0, 0, 0, 0.6), 1.5)


static func draw_lock(c: CanvasItem, center: Vector2, r: float, color := Color("#d8d0c0")) -> void:
	c.draw_arc(center + Vector2(0, -r * 0.2), r * 0.5, PI, TAU, 16, color, maxf(r * 0.22, 2.0))
	var body := Rect2(center + Vector2(-r * 0.75, -r * 0.2), Vector2(r * 1.5, r * 1.15))
	c.draw_rect(body, color)
	c.draw_circle(body.get_center() + Vector2(0, -r * 0.05), r * 0.17, Color(0.12, 0.09, 0.1))


## A flat log lying across the canvas (rounded rect with a lighter top and end rings).
static func draw_log(c: CanvasItem, rect: Rect2) -> void:
	c.draw_style_box(UiKit.box(Color("#4a2f1d"), int(rect.size.y * 0.5), 0, Color.TRANSPARENT, 0), rect)
	c.draw_style_box(UiKit.box(Color("#6b4a2b"), int(rect.size.y * 0.5), 0, Color.TRANSPARENT, 0),
			Rect2(rect.position + Vector2(rect.size.y * 0.3, 2), Vector2(rect.size.x - rect.size.y * 0.6, rect.size.y * 0.4)))
	c.draw_circle(rect.position + Vector2(rect.size.y * 0.5, rect.size.y * 0.5), rect.size.y * 0.32, Color("#8a6a3f"))


## A drawn NPC face: "tao" (Misteryosong Tao, hooded with a lantern glow) or "ermitanyo"
## (white-bearded hermit). Placeholders until the owner's NPC art exists.
static func npc_portrait(kind: String, px: int) -> Control:
	var n := _NpcFace.new()
	n.kind = kind
	n.custom_minimum_size = Vector2(px, px)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


class _NpcFace extends Control:
	var kind := "tao"

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var hood := Color("#3b2a52") if kind == "tao" else Color("#5a4a36")
		draw_style_box(UiKit.box(Color(0.1, 0.08, 0.12), int(s * 0.5), 3, Color(1, 1, 1, 0.35), 0),
				Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)))
		draw_circle(c + Vector2(0, s * 0.08), s * 0.4, hood)
		draw_circle(c + Vector2(0, s * 0.1), s * 0.26, Color("#c99a6b"))
		if kind == "ermitanyo":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.24, s * 0.12), c + Vector2(s * 0.24, s * 0.12),
				c + Vector2(s * 0.12, s * 0.46), c + Vector2(-s * 0.12, s * 0.46)]), Color("#ece6da"))
		else:
			draw_circle(c + Vector2(s * 0.3, s * 0.3), s * 0.1, Color(1, 0.8, 0.3, 0.85))
		draw_circle(c + Vector2(-s * 0.09, s * 0.06), s * 0.035, Color(0.1, 0.07, 0.07))
		draw_circle(c + Vector2(s * 0.09, s * 0.06), s * 0.035, Color(0.1, 0.07, 0.07))
