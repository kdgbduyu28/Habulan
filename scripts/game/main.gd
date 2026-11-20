extends Node
## Boot scene: hands straight over to the title screen (or the performance check scene with
## `--spike` on the command line; on phones, tap the title screen's version line 5 times).

func _ready() -> void:
	var next := "res://scenes/title.tscn"
	if "--spike" in OS.get_cmdline_user_args():
		next = "res://scenes/debug/perf_spike.tscn"
	get_tree().change_scene_to_file.call_deferred(next)
