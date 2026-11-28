extends SceneTree
## Dev helper: starts a level the way the world map's PLAY does (Game.play), intro already seen.
##   godot --path . --write-movie out.png --quit-after 60 -s res://tools/dev/shot_play.gd -- --test-save --level=1-B --hero=totoy

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var game := root.get_node("Game")
	for k in ["intro_1_1", "pre_boss", "intro_1_2", "intro_1_3", "intro_1_4", "intro_1_d"]:
		game.save.seen[k] = true
	game.call("play", game.level_id, game.selected_hero)
	for i in 40:
		await physics_frame
	var lvl = current_scene
	var cam := root.get_viewport().get_camera_3d()
	print("PLAY hero=", lvl.hero.global_position if lvl.hero else null, " cam=", cam.get_path() if cam else null, " ", cam.global_position if cam else null, " paused=", paused)
	for n in lvl.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.is_visible_in_tree():
			var ab: AABB = gi.global_transform * gi.get_aabb()
			if ab.size.length() > 40.0:
				print("  BIG ", gi.get_path(), " ", ab)
