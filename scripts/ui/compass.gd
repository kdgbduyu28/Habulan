class_name Compass
extends RefCounted
## The HUD compass: a WIDTH px strip under the objective line whose arrow points toward the
## current `objective` marker. Pure maths: the signed bearing from the camera's flat forward
## to the target (positive = to the right) and where that sits on the strip.

const WIDTH := 160.0
## Bearings beyond this sit at the strip's ends.
const SPAN := PI * 0.5


## Signed flat angle (radians) from `forward` to the direction `from` -> `to`; right is
## positive. 0 when either is degenerate.
static func bearing(forward: Vector3, from: Vector3, to: Vector3) -> float:
	var f := Vector3(forward.x, 0.0, forward.z)
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if f.length() < 0.001 or d.length() < 0.001:
		return 0.0
	f = f.normalized()
	d = d.normalized()
	var right := f.cross(Vector3.UP)
	return atan2(d.dot(right), d.dot(f))


## The arrow's x offset from the strip centre, in px (-WIDTH/2 .. WIDTH/2).
static func offset(bearing_rad: float, width := WIDTH) -> float:
	return clampf(bearing_rad / SPAN, -1.0, 1.0) * width * 0.5
