class_name LobbyFire
extends Control
## The campfire: crossed logs, layered flickering flames, a warm glow and rising embers.
## Redrawn every frame on "high" particles, ~20x per second on "low" (web).

var _t := 0.0
var _acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	_acc += delta
	var step := 0.05 if str(Display.setting("particles")) == "low" else 0.0
	if _acc >= step:
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var cx := size.x * 0.5
	var by := size.y - 18.0
	var flick := 1.0 + 0.06 * sin(_t * 11.0) + 0.04 * sin(_t * 17.3)
	# Glow on the ground and the air above it.
	for i in 4:
		var rad := (70.0 + i * 38.0) * flick
		draw_circle(Vector2(cx, by - 30.0), rad, Color(1.0, 0.55, 0.2, 0.07))
	# Back log, flames, front log.
	LobbyArt.draw_log(self, Rect2(cx - 62, by - 14, 124, 20))
	var layers := [
		[46.0, 104.0, Color("#d8431c")], [34.0, 80.0, Color("#f08a24")], [20.0, 52.0, Color("#ffe08a")],
	]
	for i in layers.size():
		var w: float = layers[i][0]
		var h: float = layers[i][1] * (1.0 + 0.12 * sin(_t * 9.0 + i * 1.7))
		var sway := sin(_t * 6.0 + i) * 6.0
		var col: Color = layers[i][2]
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - w, by - 6), Vector2(cx - w * 0.8, by - h * 0.45),
			Vector2(cx - w * 0.3 + sway * 0.5, by - h * 0.78), Vector2(cx + sway, by - h),
			Vector2(cx + w * 0.35 + sway * 0.5, by - h * 0.7), Vector2(cx + w * 0.85, by - h * 0.4),
			Vector2(cx + w, by - 6)]), col)
	LobbyArt.draw_log(self, Rect2(cx - 54, by - 2, 108, 18))
	# Embers.
	var n := 4 if str(Display.setting("particles")) == "low" else 10
	for i in n:
		var ph := fmod(_t * 0.35 + float(i) / n, 1.0)
		var p := Vector2(cx + sin(i * 3.1 + _t * 1.3) * (14.0 + ph * 26.0), by - 40.0 - ph * 170.0)
		draw_circle(p, 2.2 * (1.0 - ph * 0.6), Color(1.0, 0.75, 0.3, 1.0 - ph))
