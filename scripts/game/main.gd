extends Node
## Boot scene: hands over to the lobby, or straight into a stage with `--stage=<id>`
## (smoke runs and dev).

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			var id := arg.trim_prefix("--stage=")
			Game.start_stage.call_deferred(id, true)
			return
	get_tree().change_scene_to_file.call_deferred("res://scenes/lobby.tscn")
