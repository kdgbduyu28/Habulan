extends SceneTree
## Dev helper: starts a level, unpauses, puts the hero 3 m from a target and screenshots.
##   --near=enemy  : next to the first enemy, swinging; fires one spark burst + hurt flash at step 30
##   --near=<cell> : col,row, e.g. --near=17,15 (a hut in 1-4)
##   godot --path . --write-movie out.png --fixed-fps 30 --quit-after 90 -s res://tools/dev/shot_near.gd -- --test-save --level=dev-enemies --hero=totoy --near=enemy

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var game := root.get_node("Game")
	for k in ["intro_1_1", "pre_boss", "intro_1_2", "intro_1_3", "intro_1_4", "intro_1_d"]:
		game.save.seen[k] = true
	var near := "enemy"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--near="):
			near = a.substr(7)
	var want_level: String = game.level_id
	var want_hero: String = game.selected_hero
	for i in 60:  # let the engine settle before loading
		await physics_frame
	game.call("play", want_level, want_hero)
	# Wait for the requested level (the boot scene may show first in movie captures).
	for i in 300:
		await physics_frame
		var cs = current_scene
		if i > 20 and cs != null and cs.get("layout") != null and cs.layout.id == game.level_id \
				and cs.hero != null and cs.hero.hero_id == game.selected_hero:
			break
	var lvl = current_scene
	print("SHOT level=", lvl.layout.id if lvl.get("layout") else "?", " hero=", game.selected_hero, " args=", OS.get_cmdline_user_args())
	var target: Vector3
	var enemy: Node3D = null
	if near == "enemy":
		enemy = lvl.get_node("Enemies").get_child(0)
		target = enemy.global_position
	else:
		var p := near.split(",")
		target = lvl.layout.world_pos(float(p[0]), float(p[1]))
	var from := target + Vector3(0, 0.6, 2.5) if enemy else target + Vector3(0, 0.6, 0)
	for i in 50:
		paused = false
		lvl.hero.global_position = from if i < 3 or not enemy else lvl.hero.global_position
		lvl.hero.velocity = Vector3.ZERO
		if enemy and i > 5 and i % 8 == 0:
			var ev := InputEventAction.new()
			ev.action = "attack_light"
			ev.pressed = true
			Input.parse_input_event(ev)
		if enemy and i > 5 and i % 8 == 2:
			var up := InputEventAction.new()
			up.action = "attack_light"
			Input.parse_input_event(up)
		if enemy and i == 30 and lvl.feedback:
			lvl.feedback.sparks(enemy.global_position + Vector3(0, 0.8, 0), Color.WHITE)
			lvl.feedback.hurt_flash()
		await physics_frame
