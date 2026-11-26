class_name LevelExit
extends Area3D
## Reaching it (the hero; Level filters the body) clears the level.

signal reached(body: Node3D)

const COLOR := Color("#6b3fa0")

var marker_id: String = ""
var used: bool = false


func _init() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	reached.emit(body)


## Lights the beacon once the level is cleared.
func finish() -> void:
	if used:
		return
	used = true
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = Toon.material(COLOR, true, COLOR)
