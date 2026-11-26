class_name LevelExit
extends Area3D
## Shell only; behaviour (finish the level) comes in Task 13.

signal reached(body: Node3D)

var marker_id: String = ""


func _init() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	reached.emit(body)
