class_name MoonLight
extends DirectionalLight3D
## A world's key light: its shadows follow Display.shadow_level(), live (Settings can be opened
## from the pause menu).


func _init() -> void:
	apply_shadows(Display.shadow_level())


func _enter_tree() -> void:
	Display.graphics_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	Display.graphics_changed.disconnect(_refresh)


func _refresh() -> void:
	apply_shadows(Display.shadow_level())


## Two cascades on "high", one on "low": each one draws the whole forest again.
func apply_shadows(level: String) -> void:
	shadow_enabled = level != "off"
	directional_shadow_mode = SHADOW_PARALLEL_2_SPLITS if level == "high" else SHADOW_ORTHOGONAL
	directional_shadow_max_distance = 42.0 if level == "high" else 30.0
