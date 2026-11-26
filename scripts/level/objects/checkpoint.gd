class_name Checkpoint
extends Area3D
## Touching it (the hero; Level filters the body) makes it the respawn point. It lights up via
## emission and plays a chime the first time.

signal reached(body: Node3D)

const COLOR := Color("#e0a526")

var marker_id: String = ""
var active: bool = false


func _init() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	reached.emit(body)


## Lights the beacon. Returns true the first time (when the chime plays).
func activate() -> bool:
	if active:
		return false
	active = true
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = Toon.material(COLOR, true, COLOR)
	var audio: Node = get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("sfx"):
		audio.call("sfx", "checkpoint")
	return true
