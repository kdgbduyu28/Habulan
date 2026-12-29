extends SceneTree
## What a whole level costs to draw as a phone draws it: the camera stands on a spread of walkable
## cells, looks four ways from each, and the draws, shadow draws and triangles of every view are
## noted. Ends with the median and the worst view, and what the worst view is made of.
## Needs a window (the headless renderer counts nothing), but draws its own
## frames, so it runs at full speed behind other windows.
##   godot --path . --disable-vsync --resolution 1280x720 -s res://tools/dev/survey_draws.gd -- \
##     --test-save --level=2-1 --hero=nene [--profile=high] [--stops=16] [--who]

const YAWS := 4


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var profile := "low"
	var stops := 16
	var who := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--profile="):
			profile = a.substr(10)
		elif a.begins_with("--stops="):
			stops = int(a.substr(8))
		elif a == "--who":
			who = true
	await process_frame
	root.get_node("Display").apply_profile(profile)
	var game := root.get_node("Game")
	for id in load("res://scripts/core/db.gd").dialogue():
		game.save.seen[id] = true
	var lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	for i in 20:
		await process_frame
	lvl.process_mode = Node.PROCESS_MODE_DISABLED
	for c in lvl.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var cam := Camera3D.new()
	var from: Camera3D = root.get_viewport().get_camera_3d()
	cam.fov = from.fov
	cam.near = from.near
	cam.far = from.far
	cam.environment = from.environment
	root.add_child(cam)
	cam.make_current()
	var cells: Array = []
	for row in lvl.layout.depth:
		for col in lvl.layout.width:
			if lvl.layout.is_walkable(col, row):
				cells.append(Vector2i(col, row))
	var views: Array = []
	var vp := root.get_viewport_rid()
	for s in mini(stops, cells.size()):
		var c: Vector2i = cells[int((s + 0.5) * cells.size() / float(mini(stops, cells.size())))]
		var at: Vector3 = lvl.layout.world_pos(c.x, c.y)
		for y in YAWS:
			var yaw := TAU * y / YAWS
			cam.global_position = at + Vector3(0, 2.6, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 4.0)
			cam.rotation = Vector3(deg_to_rad(-9.0), yaw, 0)
			_settle(lvl)
			cam.force_update_transform()
			RenderingServer.force_draw(false)
			var n: Array = []
			for kind in 2:  # 0 what is seen, 1 its shadows
				n.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
				n.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000)
			views.append({"draws": n[0] + n[2], "world": n[0], "shadow": n[2], "ktris": n[1] + n[3], "cell": c, "yaw": y * 90, "cam": cam.global_transform})
	views.sort_custom(func(a, b): return a.draws < b.draws)
	var mid: Dictionary = views[views.size() / 2]
	var top: Dictionary = views[-1]
	var tris := views.map(func(v): return v.ktris)
	tris.sort()
	print("SURVEY %s median %d draws, worst %d (%d + %d shadow) at %d,%d yaw %d; k triangles median %d worst %d" % [
		lvl.layout.id, mid.draws, top.draws, top.world, top.shadow, top.cell.x, top.cell.y, top.yaw, tris[tris.size() / 2], tris[-1]])
	if who:
		cam.global_transform = top.cam
		_settle(lvl)
		_who(lvl, vp)
	quit()


## The frames FarDetail would have had to look at everything from here.
func _settle(lvl: Node) -> void:
	var fd: Node = lvl.get("far_detail")
	if fd != null and fd.on:
		for i in fd.piece_count() / fd.BATCH + 1:
			fd._process(0.0)


## Hides one owner's pieces at a time and counts what goes away.
func _who(lvl: Node, vp: RID) -> void:
	var owners := {}
	for n in lvl.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		var name := ""
		var up: Node = n
		while up != null and up != lvl:
			if up.get_script() != null and up.get_script().get_global_name() != "":
				name = up.get_script().get_global_name()
				break
			up = up.get_parent()
		if name == "":
			name = str(lvl.get_path_to(n)).get_slice("/", 0) + "/" + str(n.name).rstrip("0123456789-_@")
		if not owners.has(name):
			owners[name] = []
		owners[name].append(n)
	var all := _count(vp)
	var rows: Array = []
	for name in owners:
		for n in owners[name]:
			n.visible = false
		var less := _count(vp)
		for n in owners[name]:
			n.visible = true
		rows.append([all[0] - less[0], all[1] - less[1], name, owners[name].size()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 16):
		if r[0] > 0:
			print("  %4d draws %4dk  %s (%d pieces in the level)" % [r[0], r[1], r[2], r[3]])


func _count(vp: RID) -> Array:
	RenderingServer.force_draw(false)
	var out := [0, 0]
	for kind in 2:
		out[0] += RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		out[1] += RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000
	return out
