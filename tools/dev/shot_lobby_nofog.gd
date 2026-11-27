extends SceneTree

func _initialize() -> void:
	call_deferred("_go")

func _go() -> void:
	var game := root.get_node("Game")
	game.save.seen["intro"] = true
	game.save.seen["tao_greet"] = true
	change_scene_to_file("res://scenes/lobby3d.tscn")
	await process_frame
	await process_frame
	var env := (current_scene.get_node("Environment") as WorldEnvironment).environment
	env.fog_enabled = false
	print("ground mat: ", current_scene.get_node("Clearing").material_override)
