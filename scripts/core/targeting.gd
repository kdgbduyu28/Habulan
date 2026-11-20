class_name Targeting
extends RefCounted


## Index of the closest point within max_range of origin (ignoring height), or -1.
## Ties go to the lowest index.
static func nearest_index(origin: Vector3, points: Array, max_range: float) -> int:
	var best := -1
	var best_d := max_range * max_range
	for i in points.size():
		var p: Vector3 = points[i]
		var d := Vector2(p.x - origin.x, p.z - origin.z).length_squared()
		if d <= best_d and (best == -1 or d < best_d):
			best = i
			best_d = d
	return best
