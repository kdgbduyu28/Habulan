extends SceneTree
## Dev helper: prints the estimated first-time play length of each World 1 level for every hero.
##   godot --headless --path . -s res://tools/dev/playtime_table.gd
## Columns: id hero minutes target ok
func _initialize() -> void:
	call_deferred("_go")
func _go() -> void:
	for id in Playtime.TARGETS:
		var l := LevelLayout.load_level(id)
		var t: Array = Playtime.TARGETS[id]
		for hero in ["totoy", "nene", "teks"]:
			var m := Playtime.estimate_minutes(l, hero)
			print("%s %s %.2f %d-%d %s" % [id, hero, m, t[0], t[1], "ok" if m >= t[0] and m <= t[1] else "OUT"])
	quit()
