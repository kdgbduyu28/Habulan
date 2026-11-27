extends Node
## Boot scene. With `--level=<id>` on the command line (smoke runs, tests) it goes straight into
## that 3D level with `--hero=<id>` (both parsed by the Game autoload). Without it, it boots the
## campfire lobby (scenes/lobby3d.tscn); the dev rooms live on its world map.


func _ready() -> void:
	if Game.level_from_cli:
		Game.start_level.call_deferred(Game.level_id)
	else:
		Game.go_lobby.call_deferred()
