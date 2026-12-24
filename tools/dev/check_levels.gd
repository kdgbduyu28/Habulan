extends SceneTree
## Proves levels without running the tests: what LayoutValidator says, and the minutes estimate.
##   Godot --headless --path . -s tools/dev/check_levels.gd -- 3-1 3-2 ...
## The game's scripts are loaded after the first frame, when its autoloads exist.


func _initialize() -> void:
	await process_frame
	var layout: GDScript = load("res://scripts/core/level_layout.gd")
	var db: GDScript = load("res://scripts/core/db.gd")
	var validator: GDScript = load("res://scripts/core/layout_validator.gd")
	var playtime: GDScript = load("res://scripts/core/playtime.gd")
	var bad := 0
	for id in OS.get_cmdline_user_args():
		var l: Variant = layout.call("parse", db.call("level", id))
		var errors: Variant = validator.call("validate", l)
		var spots: int = l.markers_of("enemy").size()
		print("%s: %d problems, %.1f min (wanted %s), %d enemies" % [id, errors.size(), playtime.call("estimate_minutes", l, "totoy"),
				str((playtime.call("targets") as Dictionary).get(id)), spots])
		for e in errors:
			print("   ", e)
		bad += errors.size()
	quit(1 if bad > 0 else 0)
