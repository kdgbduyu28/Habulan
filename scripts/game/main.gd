extends Node
## Boot scene. Plan 1 goes straight into a 3D level: `--level=<id>` (default "dev-room") and
## `--hero=<id>` (default "totoy"). The lobby is not reachable until Plan 3.

func _ready() -> void:
	var level := "dev-room"
	var hero := "totoy"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			level = arg.trim_prefix("--level=")
		elif arg.begins_with("--hero="):
			hero = arg.trim_prefix("--hero=")
	Game.selected_hero = hero
	Game.start_level.call_deferred(level)
