extends SceneTree
## Dev helper: opens a level with its intro already seen, for --write-movie screenshots.
##   godot --path . --write-movie out.png --quit-after 60 -s res://tools/dev/shot_level.gd -- --test-save --level=1-1 --hero=totoy

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var game := root.get_node("Game")
	for k in ["intro", "intro_1_1", "pre_boss", "tao_greet"]:
		game.save.seen[k] = true
	var lvl := LevelLayout.load_level(game.level_id)
	var d: Dictionary = Db.level(game.level_id)
	if d.has("intro_dialogue"):
		game.save.seen[str(d.intro_dialogue)] = true
	change_scene_to_file("res://scenes/level.tscn")
