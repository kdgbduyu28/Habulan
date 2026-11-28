extends SceneTree
## Dev helper: prints how long each World 1 level takes to build (ms), twice (cold, then cached).
##   godot --headless --path . -s res://tools/dev/time_load.gd -- --test-save
func _initialize() -> void:
	call_deferred("_go")
func _go() -> void:
	var scene := load("res://scenes/level.tscn") as PackedScene
	for pass_i in 2:
		for id in ["1-1", "1-2", "1-3", "1-4", "1-D", "1-B"]:
			var lvl = scene.instantiate()
			root.add_child(lvl)
			var t0 := Time.get_ticks_msec()
			lvl.load_level(id, "totoy")
			print("LOAD pass%d %s %d ms" % [pass_i + 1, id, Time.get_ticks_msec() - t0])
			lvl.free()
			await process_frame
	quit()
