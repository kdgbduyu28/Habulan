extends SceneTree
## Dev tool: pictures of one enemy of a level going through states it is forced into.
##   godot --path . --disable-vsync --resolution 960x540 -s tools/dev/shot_foe.gd -- --test-save \
##     --level=3-B --hero=nene --foe=tikbalang --out=/dir --state=wind_charge,40 --state=kick,10 [--dist=7] [--hp=0.6]
## `--foe` is a marker id or a kind (the first one).
## `--state=name,frames` waits that many physics frames after forcing it. The hero can't be hurt.


func _initialize() -> void:
	create_timer(40.0).timeout.connect(func() -> void: quit(1))  # an error must not leave it running
	await process_frame
	var out := "/tmp"
	var foe := ""
	var dist := 7.0
	var hp := 1.0
	var states: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--foe="):
			foe = a.substr(6)
		elif a.begins_with("--dist="):
			dist = float(a.substr(7))
		elif a.begins_with("--hp="):
			hp = float(a.substr(5))
		elif a.begins_with("--state="):
			states.append(a.substr(8).split(","))
	var game := root.get_node("Game")
	for id in Db.dialogue():
		game.save.seen[id] = true
	change_scene_to_file("res://scenes/level.tscn")
	for i in 40:
		await physics_frame
	var level = current_scene
	paused = false
	var e = null
	for n in level._enemies.get_children():
		if e == null and (str(n.name) == foe or str(n.kind) == foe):
			e = n
	if e == null:
		print("no enemy '%s' here: " % foe, level._enemies.get_children().map(func(n): return str(n.name)))
		quit(1)
		return
	level.hero.invulnerable = true
	level.hero.global_position = e.global_position + Vector3(0, 0.1, dist)
	level.hero.velocity = Vector3.ZERO
	e.hp = maxi(1, int(e.max_hp * hp))
	level.hero.rotation.y = 0.0
	level.follow_cam.snap()
	for i in 30:
		paused = false
		await physics_frame
	for st in states:
		if st[0] != "-":
			e.force_state(st[0])
		for i in int(st[1]):
			paused = false
			if level._pause_menu != null:
				level._pause_menu.visible = false  # an unfocused window pauses
			await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, foe, st[0], st[1]])
	quit()
