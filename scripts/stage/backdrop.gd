class_name Backdrop
extends Node2D
## Placeholder parallax: a screen-fixed moonlit sky plus three silhouette layers
## (far hills, forest hills, near trees) that slide slower than the camera.

# [parallax factor, kind, color, seed, min_h, max_h, step]
const LAYERS := [
	[0.2, "hills", PlaceholderArt.HILLS_FAR, 11, 140.0, 330.0, 120.0],
	[0.45, "hills", PlaceholderArt.HILLS_MID, 23, 60.0, 190.0, 90.0],
	[0.7, "trees", PlaceholderArt.TREES, 37, 110.0, 230.0, 70.0],
]
const BASE_Y := 640.0

var _world_len := 0.0
var _layers: Array = []   # [Node2D, factor]


class _Sky extends Control:
	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		PlaceholderArt.draw_sky(self, size)
		PlaceholderArt.draw_moon(self, Vector2(size.x * 0.78, size.y * 0.2), 56.0)


class _Layer extends Node2D:
	var kind := "hills"
	var color := Color.WHITE
	var seed_v := 0
	var width := 0.0
	var min_h := 0.0
	var max_h := 0.0
	var step := 0.0

	func _draw() -> void:
		if kind == "hills":
			PlaceholderArt.draw_hills(self, width, Backdrop.BASE_Y, color, seed_v, min_h, max_h, step)
		else:
			PlaceholderArt.draw_trees(self, width, Backdrop.BASE_Y + 20.0, color, seed_v, min_h, max_h, step)


func setup(world_length: float, tint := Color.WHITE) -> void:
	_world_len = world_length
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -20
	var sky := _Sky.new()
	sky.modulate = tint
	sky_layer.add_child(sky)
	add_child(sky_layer)
	for spec in LAYERS:
		var l := _Layer.new()
		l.kind = spec[1]
		l.color = spec[2]
		l.seed_v = spec[3]
		l.min_h = spec[4]
		l.max_h = spec[5]
		l.step = spec[6]
		# Local x u shows at world x u + left * (1 - f); visible local range is
		# [left * f, left * f + view_w], so cover world_len * f plus a wide-screen margin.
		l.width = world_length * float(spec[0]) + 2600.0
		l.z_index = -50
		l.modulate = tint
		add_child(l)
		_layers.append([l, float(spec[0])])


## Call every frame with the camera's left edge.
func follow(cam_left: float) -> void:
	for e in _layers:
		(e[0] as Node2D).position.x = cam_left * (1.0 - float(e[1]))
