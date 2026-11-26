class_name Ladder
extends Area3D
## Climb volume. `top_y` (also meta) is the world height of the top rung; `base_y` the bottom.

var top_y: float = 0.0
var base_y: float = 0.0


func setup(base: float, top: float) -> void:
	base_y = base
	top_y = top
	set_meta("top_y", top)
	set_meta("base_y", base)
	add_to_group("ladder")


## Unit vector you face going up, for a `dir` letter (n = -Z, s = +Z, e = +X, w = -X).
static func dir_vector(dir: String) -> Vector3:
	match dir:
		"s":
			return Vector3(0, 0, 1)
		"e":
			return Vector3(1, 0, 0)
		"w":
			return Vector3(-1, 0, 0)
	return Vector3(0, 0, -1)
