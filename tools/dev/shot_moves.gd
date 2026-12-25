extends SceneTree
## Dev tool: the pause menu's Moves page and the tutorial's skill line, for each hero, as on a phone.
##   godot --path . --disable-vsync --resolution 1600x720 -s tools/dev/shot_moves.gd -- --test-save --out=/dir

var out := "/tmp"


func _initialize() -> void:
	create_timer(45.0).timeout.connect(quit.bind(1))
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var game := root.get_node("Game")
	for id in load("res://scripts/core/db.gd").dialogue():
		game.save.seen[id] = true
	var steps: PackedStringArray = load("res://scripts/ui/tutorial.gd").STEPS
	for h in ["totoy", "nene", "teks"]:
		for s in steps:
			game.save.seen["tip_" + s] = true
		game.save.seen.erase("tip_skill")
		game.select_hero(h)
		game.level_id = "1-1"
		change_scene_to_file("res://scenes/level.tscn")
		await _wait(50)
		var level = current_scene
		level.touch._set_touch_active(true)
		await _wait(10)
		await _shot(h + "_tutorial")
		level.pause()
		level._pause_menu.device = "touch"
		await _wait(6)
		if h == "totoy":
			await _shot("pause")
		var m = level._pause_menu.open_moves()
		await _wait(8)
		await _shot(h + "_moves")
		m.rows[-1].grab_focus()
		await _wait(8)
		await _shot(h + "_moves_end")
		level.resume()
	quit()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(id + ".png"))
