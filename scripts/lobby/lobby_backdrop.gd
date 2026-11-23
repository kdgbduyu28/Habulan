class_name LobbyBackdrop
extends Control
## The moonlit forest clearing behind the campfire, drawn to whatever size the screen is.

const GROUND := Color("#26331f")
const GROUND_EDGE := Color("#3f6b3a")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	PlaceholderArt.draw_sky(self, size)
	PlaceholderArt.draw_moon(self, Vector2(w * 0.14, h * 0.2), 54.0)
	PlaceholderArt.draw_hills(self, w, h * 0.62, PlaceholderArt.HILLS_FAR, 3, 40.0, 120.0, 90.0)
	PlaceholderArt.draw_trees(self, w, h * 0.66, PlaceholderArt.TREES, 11, 150.0, 260.0, 110.0)
	PlaceholderArt.draw_hills(self, w, h * 0.7, PlaceholderArt.HILLS_MID, 5, 20.0, 60.0, 70.0)
	PlaceholderArt.draw_trees(self, w, h * 0.74, PlaceholderArt.TREES_NEAR, 23, 200.0, 360.0, 170.0)
	# Clearing floor.
	draw_rect(Rect2(0, h * 0.7, w, h * 0.3 + 4.0), GROUND)
	draw_rect(Rect2(0, h * 0.7, w, 8.0), GROUND_EDGE)
	# Hanging lantern glows at both edges of the clearing.
	for x in [w * 0.04, w * 0.96]:
		draw_circle(Vector2(x, h * 0.34), 90.0, Color(1.0, 0.7, 0.3, 0.06))
		draw_circle(Vector2(x, h * 0.34), 46.0, Color(1.0, 0.75, 0.35, 0.12))
		draw_circle(Vector2(x, h * 0.34), 11.0, Color("#ffd98a"))
	# Darken the edges a little so the fire reads as the light source.
	draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.12))
