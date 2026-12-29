extends SceneTree
## The same views with FarDetail off and on: they must look alike. Saves <level>_<n>_off.png and
## _on.png, and prints how much of each pair differs.
##   godot --path . --disable-vsync --resolution 1280x720 -s res://tools/dev/shot_far.gd -- \
##     --test-save --level=1-4 --hero=nene --out=/some/dir [--stops=4]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var out := "user://"
	var stops := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--stops="):
			stops = int(a.substr(8))
	await process_frame
	root.get_node("Display").apply_profile("low")
	var game := root.get_node("Game")
	for id in load("res://scripts/core/db.gd").dialogue():
		game.save.seen[id] = true
	var lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	for i in 5:
		await process_frame
	lvl.process_mode = Node.PROCESS_MODE_DISABLED
	for c in lvl.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for p in lvl.find_children("*", "GPUParticles3D", true, false) + lvl.find_children("*", "CPUParticles3D", true, false):
		p.visible = false
	var cam := Camera3D.new()
	var from: Camera3D = root.get_viewport().get_camera_3d()
	cam.fov = from.fov
	cam.far = from.far
	root.add_child(cam)
	cam.make_current()
	var foes: Array = lvl.get_tree().get_nodes_in_group("enemies")
	for s in mini(stops, foes.size()):
		# Creatures at 24 m, where the line has just gone.
		var foe: Node3D = foes[s * foes.size() / mini(stops, foes.size())]
		cam.look_at_from_position(foe.global_position + Vector3(0, 9, 22), foe.global_position + Vector3.UP, Vector3.UP)
		cam.force_update_transform()
		var pair: Array[Image] = []
		for on in 2:
			lvl.far_detail._on_profile("low" if on else "high")
			if on:
				for i in lvl.far_detail.piece_count() / lvl.far_detail.BATCH + 1:
					lvl.far_detail._process(0.0)
			RenderingServer.force_draw(false)
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%d_%s.png" % [out, lvl.layout.id, s, ["off", "on"][on]])
			pair.append(img)
		var off := 0
		for y in range(0, pair[0].get_height(), 2):
			for x in range(0, pair[0].get_width(), 2):
				var a := pair[0].get_pixel(x, y)
				var b := pair[1].get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.15:
					off += 1
		print("FAR %s %d: %.2f%% differs" % [lvl.layout.id, s, 400.0 * off / (pair[0].get_width() * pair[0].get_height())])
	quit()
