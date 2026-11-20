extends Node
## Quality profiles and the desktop-browser portrait column.
##
## "high": real-time sun shadows, up to 8 torch lights, MSAA 2x, full 3D resolution.
## "low":  no shadows, up to 3 torch lights, no MSAA, 0.75 3D resolution (web default).

signal profile_changed(name: String)

const PROFILES := {
	"high": {"shadows": true, "max_lights": 8, "msaa": Viewport.MSAA_2X, "scale": 1.0},
	"low": {"shadows": false, "max_lights": 3, "msaa": Viewport.MSAA_DISABLED, "scale": 0.75},
}
const PORTRAIT_RATIO := 9.0 / 16.0

var _profile := "high"


func _ready() -> void:
	_profile = default_profile()
	apply_profile(_profile)
	get_tree().root.size_changed.connect(_fit_window)
	_fit_window()


func default_profile() -> String:
	return "low" if OS.has_feature("web") else "high"


func profile() -> String:
	return _profile


func setting(key: String) -> Variant:
	return PROFILES[_profile][key]


func shadows_enabled() -> bool:
	return PROFILES[_profile]["shadows"]


func max_lights() -> int:
	return PROFILES[_profile]["max_lights"]


func apply_profile(name: String) -> void:
	if not PROFILES.has(name):
		name = default_profile()
	_profile = name
	var root := get_tree().root
	root.msaa_3d = PROFILES[name]["msaa"]
	root.scaling_3d_scale = PROFILES[name]["scale"]
	profile_changed.emit(name)


## On a wide desktop browser window, keep a phone-shaped column instead of stretching.
func _fit_window() -> void:
	if not OS.has_feature("web"):
		return
	var root := get_tree().root
	var size := Vector2(root.size)
	if size.y <= 0.0:
		return
	if size.x / size.y > PORTRAIT_RATIO + 0.01:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	else:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
