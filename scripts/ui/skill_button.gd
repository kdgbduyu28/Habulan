class_name SkillButton
extends Control
## Round tap button with a cooldown sweep, rank pips and a lock below the unlock level.
## Driven by the HUD touch router (multi-touch safe), so it ignores the mouse.

signal tapped

var label := ""
var color := Color("#888888")
var cooldown_frac := 0.0  # 1 = just used, 0 = ready
var cooldown_left := 0.0
var rank := 1
var locked := false
var lock_text := ""
var counter := -1         # potion count; -1 hides it
var radius := 52.0
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(radius * 2.0, radius * 2.0)
	size = custom_minimum_size


func hit(pos: Vector2) -> bool:
	return visible and (pos - (global_position + size * 0.5)).length() <= radius + 10.0


func press() -> void:
	_pulse = 1.0
	tapped.emit()


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(_pulse - delta * 5.0, 0.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := radius * (1.0 - 0.08 * _pulse)
	var base := color.darkened(0.55) if locked else color
	draw_circle(c, r + 4.0, Color(0, 0, 0, 0.45))
	draw_circle(c, r, base)
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0)
	if cooldown_frac > 0.0 and not locked:
		# Dark wedge shrinking clockwise from the top.
		var pts := PackedVector2Array([c])
		var steps := 32
		var start := -PI / 2.0
		var sweep := TAU * cooldown_frac
		for i in steps + 1:
			var a := start + sweep * float(i) / steps
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
	var font := get_theme_default_font()
	var fs := 20 if label.length() > 2 else 30
	var text := label
	if cooldown_left > 0.05 and not locked:
		text = str(ceili(cooldown_left))
		fs = 32
	if locked:
		text = lock_text
		fs = 18
	draw_string(font, Vector2(0, c.y + fs * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs,
		Color(1, 1, 1, 0.95))
	if not locked and rank > 0 and counter < 0:
		for i in rank:
			var a := PI * 0.5 + (i - (rank - 1) * 0.5) * 0.28
			draw_circle(c + Vector2(cos(a), sin(a)) * (r - 9.0), 4.0, Color("#ffe39a"))
	if counter >= 0:
		draw_circle(c + Vector2(r * 0.7, -r * 0.7), 16, Color("#1b1214"))
		draw_string(font, c + Vector2(r * 0.7 - 16, -r * 0.7 + 7), str(counter),
			HORIZONTAL_ALIGNMENT_CENTER, 32, 20, Color.WHITE)
