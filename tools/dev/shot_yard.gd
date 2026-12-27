extends SceneTree
## Dev tool: photographs the way to the practice yard and the yard itself.
##   godot --path . --disable-vsync --resolution 1280x720 -s tools/dev/shot_yard.gd -- --test-save --out=/dir [--hero=nene]

var out := "/tmp"
var hero := "totoy"


func _initialize() -> void:
	create_timer(50.0).timeout.connect(quit.bind(1))
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--hero="):
			hero = a.substr(7)
	var game := root.get_node("Game")
	for id in Db.dialogue():
		game.save.seen[id] = true
	for k in ["forest_imp", "root_husk", "shadow_bat", "tin_soldier", "stone_sentry", "ridge_harrier"]:
		game.save.bestiary[k] = 3
	for id in ["heavy", "bash", "kick", "fan"]:
		game.save.seen["did:%s:%s" % [hero, id]] = true
	game.save.profile.level = 6
	game.select_hero(hero)
	change_scene_to_file("res://scenes/lobby3d.tscn")
	await _wait(40)
	current_scene.open_skills()
	await _wait(12)
	await _shot("skills")
	current_scene.open_moves(hero)
	await _wait(12)
	await _shot("moves")
	game.play_yard(hero)
	await _wait(60)
	var lvl = current_scene
	await _calm(lvl)
	await _shot("yard")
	lvl.hero.global_position = lvl.yard.dummies[0].global_position + Vector3(0, 0, 1.5)
	lvl.follow_cam.snap()
	await _wait(20)
	lvl.hero.kit.light()
	await _wait(8)
	await _shot("strike")
	lvl.hero.kit.did("chain")
	await _wait(5)
	await _shot("tick")
	lvl.yard.open_foes()
	await _wait(10)
	await _shot("foes")
	lvl.yard.call_foes("tin_soldier", 3)
	lvl.yard.close_foes()
	await _calm(lvl)
	await _wait(30)
	await _shot("fight")
	lvl.pause()
	await _wait(10)
	await _shot("pause")
	quit()


## The window has no focus, so the level pauses itself: wake it.
func _calm(lvl) -> void:
	for i in 6:
		await process_frame
		if paused:
			lvl.resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, hero, n])
