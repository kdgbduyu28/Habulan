extends SceneTree
## The first thing a player sees: a picture of each level as it opens, talk and all.
##   Godot --path . --disable-vsync -s tools/dev/shot_open.gd -- --test-save --hero=nene --out=/some/dir 4-1 5-3
## (No --level, or Main would open one as well.)


func _initialize() -> void:
	create_timer(55.0).timeout.connect(quit.bind(1))
	await process_frame
	var out := "/tmp"
	var hero := "totoy"
	var ids: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--hero="):
			hero = a.trim_prefix("--hero=")
		elif not a.begins_with("--"):
			ids.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	for id in ids:
		paused = false
		var lvl = load("res://scenes/level.tscn").instantiate()
		root.add_child(lvl)
		lvl.load_level(id, hero)
		for i in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, id])
		lvl.queue_free()
		await process_frame
	quit()
