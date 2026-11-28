extends SceneTree
## Dev helper: loads a level headless and prints the start marker, its cell and the hero's position.

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var game := root.get_node("Game")
	game.save.seen["intro_1_1"] = true
	game.save.seen["pre_boss"] = true
	change_scene_to_file("res://scenes/level.tscn")
	for i in 40:
		await physics_frame
	var lvl = current_scene
	var st: Dictionary = lvl.layout.markers_of("start")[0]
	var c: Dictionary = lvl.layout.cell_at(int(st.at[0]), int(st.at[1]))
	print("WHERE ", game.level_id, " start=", st.at, " cell=", c, " hero=", lvl.hero.global_position, " cam=", lvl.follow_cam.global_position if lvl.follow_cam else null)
	var cam := root.get_viewport().get_camera_3d()
	print("CAM ", cam.get_path() if cam else null, " at ", cam.global_position if cam else null, " fwd ", -cam.global_transform.basis.z if cam else null)
	if cam:
		var p := cam.global_position
		for n in lvl.find_children("*", "GeometryInstance3D", true, false):
			var gi := n as GeometryInstance3D
			if not gi.visible or not gi.is_visible_in_tree():
				continue
			var ab: AABB = gi.global_transform * gi.get_aabb()
			if ab.grow(0.05).has_point(p) or ab.intersects_segment(p, lvl.hero.global_position + Vector3.UP):
				print("  BLOCK ", gi.get_path(), " aabb=", ab)
	quit()
