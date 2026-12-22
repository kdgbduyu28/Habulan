extends SceneTree
## Run it with --disable-vsync, or macOS slows a covered window to a frame a second.
## Dev helper: loads a level, stands the hero on several cells and saves a picture of each, plus
## draw statistics. Needs a window (not --headless).
##   godot --path . --resolution 1280x720 -s res://tools/dev/shot_tour.gd -- --test-save \
##     --level=1-1 --hero=totoy --out=/some/dir --at=4,6,90 --at=30,24,270
## --profile=low draws it as the web build does. "cpu ms" is the time spent issuing the frame.
## --at is col,row,yaw with yaw in degrees clockwise from north (90 looks east), optional ,pitch.

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var out := "user://"
	var stops: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--profile="):
			root.get_node("Display").apply_profile(a.substr(10))
		elif a.begins_with("--at="):
			stops.append(a.substr(5).split(","))
	var game := root.get_node("Game")
	for k in ["intro_1_1", "pre_boss", "intro_1_2", "intro_1_3", "intro_1_4", "intro_1_d", "intro_2_1", "intro_2_2", "intro_2_3",
			"intro_2_4", "intro_2_d", "pre_boss_2"]:
		game.save.seen[k] = true
	var id: String = game.level_id
	var lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != id:
		lvl.load_level(id, game.selected_hero)
	lvl.process_mode = Node.PROCESS_MODE_ALWAYS
	for e in lvl.find_children("*", "CharacterBody3D", true, false):
		if e != lvl.hero:
			e.process_mode = Node.PROCESS_MODE_DISABLED
	for s in stops:
		var col := int(s[0])
		var row := int(s[1])
		var yaw := -deg_to_rad(float(s[2]))
		lvl.hero.global_position = lvl.layout.world_pos(col, row) + Vector3.UP * 0.1
		lvl.hero.velocity = Vector3.ZERO
		lvl.hero.facing = yaw
		lvl.follow_cam.yaw = yaw
		lvl.follow_cam.pitch = deg_to_rad(float(s[3])) if s.size() > 3 else deg_to_rad(-9.0)
		lvl.follow_cam.snap()
		for i in 20:
			paused = false
			await process_frame
		for c in lvl.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		var vp := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		var ms := 0.0
		for i in 10:
			paused = false
			await process_frame
			ms += RenderingServer.viewport_get_measured_render_time_cpu(vp) / 10.0
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%d_%d.png" % [out, id, col, row]
		root.get_viewport().get_texture().get_image().save_png(path)
		print(path, "  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"  tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				"  cpu ms ", snappedf(ms, 0.01))
	quit()
