extends SceneTree
## Dev helper: prints the estimated first-time play length of each level for every hero.
##   godot --headless --path . -s res://tools/dev/playtime_table.gd
## Columns: id hero minutes target ok
## The game's scripts are loaded after the first frame, when its autoloads exist.
func _initialize() -> void:
	await process_frame
	var playtime: GDScript = load("res://scripts/core/playtime.gd")
	var layout: GDScript = load("res://scripts/core/level_layout.gd")
	var db: GDScript = load("res://scripts/core/db.gd")
	var targets: Dictionary = playtime.call("targets")
	for id in targets:
		if (db.call("level", id) as Dictionary).is_empty():
			continue
		var l: Variant = layout.call("parse", db.call("level", id))
		var t: Array = targets[id]
		for hero in ["totoy", "nene", "teks"]:
			var m: float = playtime.call("estimate_minutes", l, hero)
			print("%s %s %.2f %d-%d %s" % [id, hero, m, t[0], t[1], "ok" if m >= t[0] and m <= t[1] else "OUT"])
	quit()
