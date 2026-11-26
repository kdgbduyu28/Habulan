extends Node
## Boot scene. Plan 1 goes straight into a 3D level: `--level=<id>` (default "dev-room") and
## `--hero=<id>` (default "totoy") are parsed by the Game autoload. The lobby is not reachable
## until Plan 3.

func _ready() -> void:
	Game.start_level.call_deferred(Game.level_id)
