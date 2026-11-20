class_name Joystick
extends Control
## Floating thumb stick: touch anywhere in this control's rect to place it, drag to move.
## Tracks its own touch index so other fingers can tap skills at the same time.
## Fed by the HUD's touch router (mouse is emulated as touch on desktop).

signal moved(dir: Vector2)

const RADIUS := 90.0
const DEADZONE := 0.12

var touch_index := -1
var center := Vector2.ZERO
var knob := Vector2.ZERO
var value := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func owns(index: int) -> bool:
	return index == touch_index


func try_start(index: int, pos: Vector2) -> bool:
	if touch_index != -1 or not get_global_rect().has_point(pos):
		return false
	touch_index = index
	center = pos - global_position
	knob = center
	_update(pos)
	return true


func drag(index: int, pos: Vector2) -> void:
	if index == touch_index:
		_update(pos)


func release(index: int) -> void:
	if index == touch_index:
		reset()


func reset() -> void:
	touch_index = -1
	value = Vector2.ZERO
	knob = center
	moved.emit(Vector2.ZERO)
	queue_redraw()


func _update(pos: Vector2) -> void:
	var local := pos - global_position
	var off := (local - center).limit_length(RADIUS)
	knob = center + off
	var v := off / RADIUS
	value = v if v.length() > DEADZONE else Vector2.ZERO
	moved.emit(value)
	queue_redraw()


func _draw() -> void:
	if touch_index == -1:
		# Hint where the stick lives.
		var c := Vector2(size.x * 0.32, size.y * 0.62)
		draw_circle(c, RADIUS, Color(1, 1, 1, 0.06))
		draw_arc(c, RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.18), 3.0)
		draw_circle(c, 34, Color(1, 1, 1, 0.14))
		return
	draw_circle(center, RADIUS, Color(0, 0, 0, 0.28))
	draw_arc(center, RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	draw_circle(knob, 38, Color(1, 1, 1, 0.55))
