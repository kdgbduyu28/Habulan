extends SceneTree
## Every enemy's look, and a hut, from loose pieces and joined (Toon.join): they must look alike.
## Prints how many meshes each needs and how much of the two pictures differs.
##   Godot --path . --resolution 1600x900 -s tools/dev/shot_join.gd -- --out=/some/dir


func _initialize() -> void:
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	await process_frame  # the autoloads first
	var builder: GDScript = load("res://scripts/level/level_builder.gd")
	var looks: GDScript = load("res://scripts/level/enemies/looks/enemy_look.gd")
	var db: GDScript = load("res://scripts/core/db.gd")
	var kinds: Array = db.enemies().keys()
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3, -12), Vector3(0, 0, 0))
	var shots: Array[Image] = []
	var count: Array = [{}, {}]
	for i in 2:
		looks.set("joining", i == 1)
		var all := Node3D.new()
		world.add_child(all)
		for k in kinds.size():
			var def: Dictionary = db.enemy(kinds[k])
			var look: Node3D = looks.for_kind(kinds[k], def)
			look.position = Vector3(9.0 - 2.0 * (k % 10), 3.4 - 2.1 * int(k / 10.0), 0)
			all.add_child(look)
			look.build(def, 1.1)
			look.rotation.y = 0.4
			count[i][kinds[k]] = look.find_children("*", "MeshInstance3D", true, false).size()
		for n in 6:
			await process_frame
		shots.append(root.get_texture().get_image())
		shots[i].save_png(out.path_join("looks_%s.png" % ["loose", "joined"][i]))
		all.free()
	var off := 0
	for y in range(0, shots[0].get_height(), 2):
		for x in range(0, shots[0].get_width(), 2):
			var a := shots[0].get_pixel(x, y)
			var b := shots[1].get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.08:
				off += 1
	for k in kinds:
		print("JOIN %s: %d -> %d" % [k, count[0][k], count[1][k]])
	print("JOIN differs: %d of %d points" % [off, shots[0].get_width() * shots[0].get_height() / 4])
	for i in 2:
		var hut := Node3D.new()
		hut.position.x = -2.4 + 4.8 * i
		builder._add_kubo(hut, 3.0)
		hut.add_child(builder.make_hut_roof(3.0))
		if i == 1:
			load("res://scripts/level/toon.gd").join(hut)
		world.add_child(hut)
	cam.look_at_from_position(Vector3(0, 3.2, 8.5), Vector3(0, 1.6, 0))
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("huts.png"))
	quit()
