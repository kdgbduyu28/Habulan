extends SceneTree
## A picture of the dark screen after a fall.  godot --path . -s res://tools/dev/shot_fall.gd --
##   --test-save --level=1-B --hero=nene --shot=/abs/out.png [--kind=aswang]

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	await process_frame
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			out = a.substr(7)
	var game := root.get_node("Game")
	for id in load("res://scripts/core/db.gd").dialogue():
		game.save.seen[id] = true
	var lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	for i in 60:
		await process_frame
	var info = load("res://scripts/level/hit_info.gd").new()
	var hero = lvl.hero
	lvl.result.deaths = 3
	hero.vitals.quarters = 1
	if info != null:
		info.attacker = lvl._enemies.get_child(0)
		info.damage_q = 4
	hero.take_damage(4, Vector3.ZERO, info)
	for i in 90:
		await process_frame
	print("tip: ", lvl._tip.text)
	root.get_texture().get_image().save_png(out)
	quit()
