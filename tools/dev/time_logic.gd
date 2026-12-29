extends SceneTree
## How long a level's scripts and physics take per frame, with nothing drawn: the hero stands at the
## start, then beside each of a few creatures so that they wake up. Prints the usual and the slowest
## frame (ms), then what is left when one group of nodes at a time is switched off.
##   godot --headless --fixed-fps 60 --path . -s res://tools/dev/time_logic.gd -- --test-save --level=6-3 --hero=nene [--who]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	await process_frame
	root.get_node("Display").apply_profile("low")
	var game := root.get_node("Game")
	for id in load("res://scripts/core/db.gd").dialogue():
		game.save.seen[id] = true
	var lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	for i in 60:
		await process_frame
	var foes: Array = get_nodes_in_group("enemies")
	var all: Array = []
	for s in mini(5, foes.size()):
		var foe = foes[s * foes.size() / mini(5, foes.size())]
		if not is_instance_valid(foe):
			continue
		lvl.hero.global_position = foe.global_position + Vector3(2.5, 0.3, 0)
		lvl.hero.velocity = Vector3.ZERO
		await _run(lvl, 90, all)
	_say("LOGIC %s, %d creatures" % [lvl.layout.id, foes.size()], all)
	if OS.get_cmdline_user_args().has("--who"):
		var groups := {"enemies": foes.filter(func(f): return is_instance_valid(f)), "hero": [lvl.hero], "hud": [lvl.hud], "hud's drawing": [lvl.hud._canvas],
				"touch": [lvl.touch], "ambience": [lvl.get_node_or_null("Ambience")], "far_detail": [lvl.far_detail], "camera": [lvl.follow_cam],
				"objects": lvl.world.get_node("Objects").get_children(), "lock_on": [lvl.lock_on]}
		print("  dozing: %d of %d" % [groups.enemies.filter(func(f): return f.has_method("_dozes") and f._dozes()).size(), groups.enemies.size()])
		var base: Array = []
		await _run(lvl, 120, base)
		_say("  all", base)
		for g in groups:
			var was := {}
			for n in groups[g]:
				if n != null and is_instance_valid(n):
					was[n] = n.process_mode
					n.process_mode = Node.PROCESS_MODE_DISABLED
					if n == lvl.hud._canvas:
						n.visible = false
			var t: Array = []
			await _run(lvl, 120, t)
			_say("  without %s" % g, t)
			for n in was:
				if is_instance_valid(n):
					n.process_mode = was[n]
					if n == lvl.hud._canvas:
						n.visible = true
	quit()


func _run(lvl: Node, frames: int, into: Array) -> void:
	for i in frames:
		paused = false
		lvl.hero.vitals.quarters = lvl.hero.vitals.max_quarters
		var from := Time.get_ticks_usec()
		await process_frame
		into.append((Time.get_ticks_usec() - from) / 1000.0)


func _say(what: String, t: Array) -> void:
	t.sort()
	print("%s: usual %.2f  slow %.2f  slowest %.2f" % [what, t[t.size() / 2], t[int(t.size() * 0.98)], t[-1]])
