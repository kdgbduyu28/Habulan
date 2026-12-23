extends SceneTree
## Dev: contact sheets of the hero's moves, six frames each, beside a forest imp.
##   godot --path . --fixed-fps 60 --disable-vsync -s tools/dev/shot_combat.gd -- --test-save --hero=totoy --out=/some/dir

const FRAMES := 6
const CELL := Vector2i(320, 240)

var hero_id := "totoy"
var out := "/tmp"
var only := ""  ## one move by name
var level  ## untyped: the game classes need the autoloads, which come after this script


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hero="):
			hero_id = a.get_slice("=", 1)
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			out = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 720)
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(level)
	level.load_level("dev-room", hero_id)
	await _wait(20)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.2
	root.add_child(sun)
	var h = level.hero
	var home: Vector3 = level.layout.world_pos(4.0, 4.0) + Vector3.UP * 0.1  # middle of the arena
	h.facing = 0.0
	var sheet := Image.create(CELL.x * FRAMES, CELL.y * _moves().size(), false, Image.FORMAT_RGB8)
	var row := 0
	for m in _moves():
		if only != "" and m[0] != only:
			continue
		for a in ["move_forward", "dodge"]:
			Input.action_release(a)
		h.revive(home)
		h.velocity = Vector3.ZERO
		for e in get_nodes_in_group("enemies"):
			e.queue_free()
		await process_frame
		var foe = level.spawn_enemy("forest_imp", home + h._facing_dir() * 1.7)
		foe.hp = 9999
		foe.target = null
		level.follow_cam.yaw = h.facing + 0.9
		level.follow_cam.pitch = -0.15
		await _wait(30)
		var time: float = m[1]
		await (m[2] as Callable).call(h)
		for i in FRAMES:
			await _wait(maxi(1, roundi(time / FRAMES * 60.0)))
			RenderingServer.force_draw(false)  # macOS stops drawing a covered window by itself
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var c := Vector2i(img.get_width() / 2, img.get_height() / 2)
			var part := img.get_region(Rect2i(c - Vector2i(img.get_width() / 5, img.get_height() / 5), Vector2i(img.get_width() * 2 / 5, img.get_height() * 2 / 5)))
			part.resize(CELL.x, CELL.y)
			sheet.blit_rect(part, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
		print(row, " ", m[0])
		row += 1
	sheet.save_png(out.path_join("combat_%s.png" % hero_id))
	quit()


## Steps `n` frames; a window without focus would otherwise sit in the pause menu.
func _wait(n: int) -> void:
	for i in n:
		await process_frame
		if paused:
			level._close_pause()
			paused = false


func _moves() -> Array:
	var roll := func(dir: Vector3) -> Callable:
		return func(h) -> void:
			h.begin_dodge(dir.rotated(Vector3.UP, h.facing))
	var list := [["dodge", 0.4, roll.call(Vector3.FORWARD)], ["dodge right", 0.4, roll.call(Vector3.RIGHT)]]
	list.append(["sprint", 0.7, func(h) -> void:
		Input.action_press("move_forward")
		Input.action_press("dodge")
		await _wait(30)])
	list.append(["out of a dodge", 0.6, func(h) -> void:
		h.begin_dodge(Vector3.RIGHT.rotated(Vector3.UP, h.facing))
		h._dodge_queue = "light"
		await _wait(15)])
	list.append(["jump attack", 0.5, func(h) -> void:
		h.velocity.y = 7.0
		await _wait(8)
		h.kit.light()])
	if hero_id == "totoy":
		for mv in ["slice", "diag", "kick", "spin", "dual", "heavy"]:
			list.append([mv, 0.5, func(h) -> void: h.kit._start_move(10, 0, 0.45, mv, mv == "heavy", 1 if mv != "slice" else 0)])
	else:
		for i in 3:
			list.append(["light %d" % i, 0.4, func(h) -> void: h.kit.light()])
			list.append(["heavy %d" % i, 0.6, func(h) -> void: h.vitals.stamina = 100.0; h.kit.heavy()])
	return list
