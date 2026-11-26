class_name Checkpoint
extends Area3D
## Shell only; behaviour (activation, respawn point) comes in Task 13.

signal reached(body: Node3D)

var marker_id: String = ""


func _init() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	reached.emit(body)
