extends SceneTree
## A hut from loose pieces beside the same hut joined into one mesh (Toon.join): they must look alike.
##   Godot --path . -s tools/dev/shot_join.gd -- --out=/some/file.png


func _initialize() -> void:
	var out := "user://join.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	await process_frame  # the autoloads first
	var builder: GDScript = load("res://scripts/level/level_builder.gd")
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	world.add_child(sun)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.2, 8.5), Vector3(0, 1.6, 0))
	for i in 2:
		var hut := Node3D.new()
		hut.position.x = -2.4 + 4.8 * i
		hut.rotation.y = 0.5
		builder._add_kubo(hut, 3.0)
		hut.add_child(builder.make_hut_roof(3.0))
		if i == 1:
			load("res://scripts/level/toon.gd").join(hut)
		world.add_child(hut)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
