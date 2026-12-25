extends SceneTree
## What a level is made of, by the number of things the renderer has to draw: every mesh surface in
## view of the opening camera, grouped by who owns it.
##   godot --headless --path . -s res://tools/dev/count_draws.gd -- --test-save --level=2-1 --hero=nene


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	await process_frame
	var game := root.get_node("Game")
	for id in load("res://scripts/core/db.gd").dialogue():
		game.save.seen[id] = true
	var lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	for i in 60:
		await process_frame
	if DisplayServer.get_name() != "headless":
		var kinds := {"world": 0, "shadows": 1, "screen": 2}
		for k in kinds:
			print("  passes: %s %d draws" % [k, RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kinds[k], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		print("  passes: %d thousand triangles" % (RenderingServer.viewport_get_render_info(root.get_viewport_rid(), 0, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000))
		for h in [lvl.hud, lvl.touch]:
			h.visible = false
		for i in 5:
			await process_frame
		print("  passes: screen %d draws without hud and touch" % RenderingServer.viewport_get_render_info(root.get_viewport_rid(), 2, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	var cam := root.get_viewport().get_camera_3d()
	var planes := cam.get_frustum()
	var seen := {}
	var casts := {}
	var total := 0
	var again := 0
	var groups := {}
	var bands := {}
	for n in lvl.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		var box: AABB = n.global_transform * n.get_aabb()
		var out := false
		for p: Plane in planes:
			var far := box.position
			for a in 3:
				if p.normal[a] < 0.0:
					far[a] += box.size[a]
			out = out or p.is_point_over(far)
		if out or (n.visibility_range_end > 0.0 and cam.global_position.distance_to(box.get_center()) > n.visibility_range_end):
			continue
		var parts := 1
		if n is MeshInstance3D:
			parts = 0
			for i in (n.mesh.get_surface_count() if n.mesh != null else 0):
				var m: Material = n.get_active_material(i)
				while true:
					parts += 1
					if m == null or m.next_pass == null:
						break
					m = m.next_pass
					again += 1
		var who := ""
		var up: Node = n
		while up != null and up != lvl:
			if up.get_script() != null and up.get_script().get_global_name() != "":
				who = up.get_script().get_global_name()
				break
			up = up.get_parent()
		if who == "":
			who = str(lvl.get_path_to(n)).get_slice("/", 0) + "/" + str(lvl.get_path_to(n)).get_slice("/", 1) + ":" + n.get_class()
		if n is MultiMeshInstance3D:
			parts = 0
			for i in n.multimesh.mesh.get_surface_count():
				parts += 1
			var away := int(maxf(0.0, cam.global_position.distance_to(box.get_center()) - 0.5 * Vector2(box.size.x, box.size.z).length()) / 20.0) * 20
			bands[away] = int(bands.get(away, 0)) + parts
			var g := str(n.name).rstrip("0123456789-").rstrip("_").rstrip("0123456789-").rstrip("_")
			groups[g] = groups.get(g, [0, 0, 0])
			groups[g] = [groups[g][0] + 1, groups[g][1] + parts, groups[g][2] + n.multimesh.instance_count]
		seen[who] = int(seen.get(who, 0)) + parts
		total += parts
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casts[who] = int(casts.get(who, 0)) + parts
	var keys := seen.keys()
	keys.sort_custom(func(a, b): return seen[a] > seen[b])
	var lights := []
	for n in lvl.find_children("*", "Light3D", true, false):
		if n.is_visible_in_tree():
			lights.append("%s%s" % [n.get_class().left(4), "+shadow" if n.shadow_enabled else ""])
	print("  lights: ", lights)
	print("DRAWS %s: %d in view, %d of them outlines" % [lvl.layout.id, total, again])
	for k in keys.slice(0, 14):
		print("  %4d  %s  (%d cast shadows)" % [seen[k], k, casts.get(k, 0)])
	var gk := groups.keys()
	gk.sort_custom(func(a, b): return groups[a][1] > groups[b][1])
	for g in gk.slice(0, 16):
		print("    tiles %s: %d batches, %d draws, %d pieces" % [g, groups[g][0], groups[g][1], groups[g][2]])
	for d in lvl.find_children("Decor", "Node3D", true, false):
		var kinds := {}
		for m in d.find_children("*", "MeshInstance3D", true, false):
			var k := str(d.get_path_to(m)).get_slice("/", 0).rstrip("0123456789@")
			kinds[k] = int(kinds.get(k, 0)) + 1
		print("  decor meshes: ", kinds)
	print("  metres away -> tile draws: ", bands)
	quit()
