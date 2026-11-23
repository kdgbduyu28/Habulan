class_name CameraMath
extends RefCounted
## Pure framing math for the forward-only side-scroll camera.

## Left edge of the view: follows the hero with `lead` of the view behind him, never goes back.
static func forward_left(prev_left: float, hero_x: float, view_w: float, lead := 0.4) -> float:
	return maxf(prev_left, hero_x - view_w * lead)


## World range the camera may show inside a lock arena. An arena at least as wide as the
## view is used as is; a narrower one (wide phone) is centred, so the view is exactly view_w.
static func arena_bounds(from: float, to: float, view_w: float) -> Vector2:
	if to - from >= view_w:
		return Vector2(from, to)
	var c := (from + to) * 0.5
	return Vector2(c - view_w * 0.5, c + view_w * 0.5)


## Where enemies appear: just past the left or right edge of the view.
static func spawn_x(side: String, left: float, view_w: float) -> float:
	return left - 40.0 if side == "left" else left + view_w + 40.0
