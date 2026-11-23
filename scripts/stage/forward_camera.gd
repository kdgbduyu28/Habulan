class_name ForwardCamera
extends Camera2D
## Forward-only camera: the left edge never moves back, so it is a wall for the hero
## (he is clamped to x >= left + 24). lock_arena() pins the view to a boss/wave arena.

const WALL_PAD := 24.0
const LOCK_SPEED := 1400.0  # px/s the view slides into a lock arena
const FLOOR_Y := 720.0      # world y kept at the bottom edge of the view

var target: Node2D
var left := 0.0
var locked := false
var _bounds := Vector2.ZERO


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	make_current()
	_apply(view_size())


func view_size() -> Vector2:
	return get_viewport_rect().size


func view_w() -> float:
	return view_size().x


## Pin the view to a world range (see CameraMath.arena_bounds for narrow arenas).
func lock_arena(from: float, to: float) -> void:
	_bounds = CameraMath.arena_bounds(from, to, view_w())
	locked = true


func unlock() -> void:
	locked = false


## Hero clamp range for the current view.
func min_x() -> float:
	return left + WALL_PAD


func max_x() -> float:
	return left + view_w() - WALL_PAD if locked else INF


func _physics_process(delta: float) -> void:
	var vs := view_size()
	if target != null and is_instance_valid(target):
		var want := CameraMath.forward_left(left, target.global_position.x, vs.x)
		if locked:
			want = clampf(want, _bounds.x, maxf(_bounds.y - vs.x, _bounds.x))
			left = move_toward(left, want, LOCK_SPEED * delta)
		else:
			left = want
	_apply(vs)


func _apply(vs: Vector2) -> void:
	global_position = Vector2(left + vs.x * 0.5, FLOOR_Y - vs.y * 0.5)
