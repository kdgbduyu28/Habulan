extends SceneTree
## What the things that happen in a fight cost one at a time (ms, the first time and usually), and
## what each kind of creature costs to make: a phone needs several times as long.
##   godot --headless --fixed-fps 60 --path . -s res://tools/dev/time_parts.gd -- --test-save --level=3-2 --hero=nene

const TIMES := 24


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
	for i in 30:
		await process_frame
	var foes := get_nodes_in_group("enemies")
	var foe = foes[0]
	var at: Vector3 = foe.global_position + Vector3.UP
	var hud = load("res://scripts/ui/hud3d.gd")
	var feedback = load("res://scripts/level/feedback.gd")
	var n := [0]
	await _time("damage number", func(): hud.damage_number(foe, at, 7 + n[0], false); n[0] += 13)
	await _time("sparks", func(): lvl.sparks(at, Color.WHITE))
	await _time("impact", func(): lvl.impact(at, Color.WHITE, 1.0))
	await _time("dust", func(): lvl.dust(at, 8))
	await _time("flash_white", func(): feedback.flash_white(foe))
	await _time("sound", func(): root.get_node("Audio").sfx_at(["smash", "roar", "gong", "bell", "howl", "clang"][n[0] % 6], at); n[0] += 1)
	await _time("red edge", func(): lvl.hurt_flash())
	await _time("find path", func():
		if foe._agent != null:
			foe._agent.target_position = lvl.hero.global_position + Vector3(n[0] % 5, 0, 0)
			foe._agent.get_next_path_position()
		n[0] += 1)
	if OS.get_cmdline_user_args().has("--kinds"):
		var enemies: Dictionary = load("res://scripts/core/db.gd").load_json("res://data/enemies.json")
		for kind in enemies:
			if enemies[kind] is Dictionary:
				await _time("make " + kind, func():
					var e = lvl.spawn_enemy(kind, at)
					if e != null:
						e.queue_free(), 5)
	quit()


func _time(what: String, f: Callable, times := TIMES) -> void:
	var t: Array[float] = []
	for i in times:
		var from := Time.get_ticks_usec()
		f.call()
		t.append((Time.get_ticks_usec() - from) / 1000.0)
		await process_frame
		await process_frame
	var first := t[0]
	t.remove_at(0)
	t.sort()
	print("PART %-22s first %.2f  usual %.2f  slowest after %.2f" % [what, first, t[t.size() / 2], t[-1]])
