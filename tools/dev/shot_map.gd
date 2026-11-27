extends SceneTree
## Dev helper: lobby with the intro seen, then the world map (screenshots via --write-movie).

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var game := root.get_node("Game")
	game.save.seen["intro"] = true
	game.save.seen["tao_greet"] = true
	change_scene_to_file("res://scenes/lobby3d.tscn")
	await process_frame
	await process_frame
	current_scene.call("start_adventure")
