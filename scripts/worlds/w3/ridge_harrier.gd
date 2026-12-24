class_name RidgeHarrier
extends Bat
## Ridge harrier (brain "harrier"): a hawk of the cliffs. It circles and dives like a bat, but it
## is heavier: it lands after a dive and sits on the ground a moment, open to anything.

const PERCH_Y := 0.15
const SETTLE := 5.0


func _figure_height() -> float:
	return 0.75


func _move(delta: float) -> void:
	if _state != "recover":
		super._move(delta)
		return
	_knock_vel = _knock_vel.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	velocity = _knock_vel + Vector3.UP * clampf((_floor_y() + PERCH_Y - global_position.y) * SETTLE, -8.0, 8.0)
	move_and_slide()
