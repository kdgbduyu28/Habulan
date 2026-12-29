extends Node
## Quality profiles and the Graphics settings (save.settings), applied live.
##
## "high": desktop and APK, full particle counts.
## "low":  web and phone default, reduced particles.
##
## Also owns two always-on layers: the FPS counter and "Turn your phone" (a phone or tablet
## held upright in a browser, where the landscape game would be tiny).

signal profile_changed(name: String)
## Any graphics setting changed (shadows, scale, ...): moon lights listen to it.
signal graphics_changed

const PROFILES := {
	"high": {"particles": "high"},
	"low": {"particles": "low"},
}
const SHADOW_LEVELS: PackedStringArray = ["off", "low", "high"]
const SCALE_MIN := 0.5
const FPS_LIMITS := {"off": 0, "30": 30, "60": 60, "120": 120}
const FPS_REFRESH := 0.25
const FPS_LAYER := 120
const TURN_LAYER := 125

## Phone or tablet; tests set it.
var handheld := false
var _profile := "high"
var _shadows := "auto"
## The fullscreen choice last applied. The window only changes when the setting does, so a
## window the player made full screen by other means is left alone.
var _fullscreen := false
## The player's resolution, and what is taken off it while frames fall behind.
var _render_scale := 1.0
var _auto_on := true
var _auto := AutoScale.new()
## An even 30 for a phone that can't keep near 60 (setting steady_pace).
var _pace_on := true
var _pace := SteadyPace.new()
var _fps_limit := 0
var _fps_layer: CanvasLayer
var _fps_label: Label
var _fps_t := 0.0
## The longest frame of the last second or so, for the counter: [this half, the half before] (ms).
var _slowest: Array[float] = [0.0, 0.0]
var _slow_t := 0.0
var _turn_layer: CanvasLayer


func _ready() -> void:
	# Only what moves on physics ticks (hero, foes, shots, the camera) opts in to being drawn in
	# between them; everything tweened per frame keeps its own timing.
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS
	handheld = _is_handheld()
	if handheld and OS.has_feature("web"):
		# What the engine gives phone apps by itself; in a phone's browser it doesn't know.
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	_profile = default_profile()
	_build_fps()
	_build_turn()
	apply_profile(_profile)


func default_profile() -> String:
	return "low" if OS.has_feature("web") or handheld else "high"


func profile() -> String:
	return _profile


func setting(key: String) -> Variant:
	return PROFILES[_profile][key]


func apply_profile(name: String) -> void:
	if not PROFILES.has(name):
		name = default_profile()
	_profile = name
	profile_changed.emit(name)
	graphics_changed.emit()


## Applies the Graphics section of `s` (save.settings): quality, shadows, resolution,
## anti-aliasing, FPS limit and counter, full screen.
func apply_settings(s: Dictionary) -> void:
	_shadows = str(s.get("shadows", "auto"))
	apply_profile(str(s.get("quality", "")))
	var root := get_tree().root
	_render_scale = clampf(float(s.get("render_scale", 1.0)), SCALE_MIN, 1.0)
	_auto_on = bool(s.get("auto_scale", true))
	_auto.reset()
	_pace_on = bool(s.get("steady_pace", true))
	_pace.reset()
	_apply_scale()
	root.msaa_3d = msaa_for(str(s.get("antialias", "auto")), _profile == "high" and can_fullscreen())
	_fps_limit = int(FPS_LIMITS.get(str(s.get("fps_limit", "off")), 0))
	_apply_limit()
	_fps_layer.visible = bool(s.get("show_fps", false))
	var full := bool(s.get("fullscreen", false))
	if can_fullscreen() and full != _fullscreen:
		_fullscreen = full
		if DisplayServer.get_name() != "headless":
			root.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED


func _apply_scale() -> void:
	get_tree().root.scaling_3d_scale = clampf(_render_scale * (_auto.scale() if _auto_on else 1.0), SCALE_MIN, 1.0)


## The player's limit, or the even 30 while it is held (in levels only: the camp is light).
func _apply_limit() -> void:
	var held := _pace.holding and get_tree().get_first_node_in_group("level") != null
	var want := mini(_fps_limit, SteadyPace.HOLD) if held and _fps_limit > 0 else (SteadyPace.HOLD if held else _fps_limit)
	if Engine.max_fps != want:
		Engine.max_fps = want


## Counts one frame of play toward sharpness and pace.
func _watch(real: float) -> void:
	var target := target_fps(DisplayServer.screen_get_refresh_rate(), Engine.max_fps)
	if _auto_on and _auto.feed(real, target):
		_apply_scale()
	if handheld and _pace_on and _pace.feed(real, target, not _auto_on or _auto.is_spent()):
		_auto.relax()  # half the frames leave time for a sharper picture


## What the frame rate should reach: 60, or less on a slower screen or a lower limit.
static func target_fps(refresh: float, limit: int) -> float:
	var t := 60.0
	if refresh > 1.0:
		t = minf(t, refresh)
	return minf(t, float(limit)) if limit > 0 else t


## "off" | "low" | "high": the setting, or the quality profile's own for "auto".
func shadow_level() -> String:
	return _shadows if SHADOW_LEVELS.has(_shadows) else _profile


## "auto" smooths edges only where it is cheap: a desktop on the high profile (`strong`).
static func msaa_for(choice: String, strong: bool) -> Viewport.MSAA:
	match choice:
		"2x":
			return Viewport.MSAA_2X
		"4x":
			return Viewport.MSAA_4X
		"auto":
			return Viewport.MSAA_2X if strong else Viewport.MSAA_DISABLED
	return Viewport.MSAA_DISABLED


## Browsers and phones run their own full screen.
static func can_fullscreen() -> bool:
	return not (OS.has_feature("web") or OS.has_feature("mobile"))


## The same rule as TouchControls3D.starts_in_touch_mode, which an autoload can't name: it would
## compile the whole level before the autoloads exist.
static func _is_handheld() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
			or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())


# --- FPS counter and "Turn your phone" ---------------------------------------------------------

static func needs_turn(window: Vector2i, is_handheld: bool) -> bool:
	return is_handheld and window.x > 0 and window.y > window.x


func turn_visible() -> bool:
	return _turn_layer.visible


func fps_visible() -> bool:
	return _fps_layer.visible


## Shows or hides "Turn your phone" for a window of `window` pixels. A level pauses behind it.
func update_turn(window: Vector2i) -> void:
	_turn_layer.visible = needs_turn(window, handheld)
	if _turn_layer.visible:
		get_tree().call_group("level", "pause")


func _process(delta: float) -> void:
	if not get_tree().paused and DisplayServer.get_name() != "headless" \
			and get_tree().get_first_node_in_group("level") != null:
		_watch(delta / maxf(Engine.time_scale, 0.01))
	_apply_limit()
	if _fps_layer.visible:
		_slowest[0] = maxf(_slowest[0], delta / maxf(Engine.time_scale, 0.01) * 1000.0)
		_slow_t += delta / maxf(Engine.time_scale, 0.01)
		if _slow_t >= 1.0:
			_slow_t = 0.0
			_slowest = [0.0, _slowest[0]]
	_fps_t -= delta
	if _fps_t > 0.0:
		return
	_fps_t = FPS_REFRESH
	if handheld:
		update_turn(get_tree().root.size)
	if _fps_layer.visible:
		_fps_label.text = fps_text(int(Engine.get_frames_per_second()), maxf(_slowest[0], _slowest[1]),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), get_tree().root.scaling_3d_scale) \
				+ ("   held at %d" % SteadyPace.HOLD if _pace.holding else "")


## What a player's screenshot should tell: the rate, the worst hitch, how much is being drawn and
## how sharp the picture is right now.
static func fps_text(fps: int, slowest_ms: float, draws: int, sharpness: float) -> String:
	return "%d FPS   slowest %d ms   %d draws   %d%% sharp" % [fps, roundi(slowest_ms), draws, roundi(sharpness * 100.0)]


func _build_fps() -> void:
	_fps_layer = CanvasLayer.new()
	_fps_layer.name = "Fps"
	_fps_layer.layer = FPS_LAYER
	_fps_layer.visible = false
	add_child(_fps_layer)
	_fps_label = UiKit.label("", 20, UiKit.OK, HORIZONTAL_ALIGNMENT_CENTER)
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_fps_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_layer.add_child(_fps_label)


func _build_turn() -> void:
	_turn_layer = CanvasLayer.new()
	_turn_layer.name = "TurnPhone"
	_turn_layer.layer = TURN_LAYER
	_turn_layer.visible = false
	add_child(_turn_layer)
	var bg := UiKit.dimmer(1.0)
	bg.color = UiKit.BG
	_turn_layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_layer.add_child(center)
	var col := UiKit.vbox(40)
	center.add_child(col)
	# Upright, the 1280-wide canvas is squeezed onto a phone's short side: everything is big.
	var tex := UiKit.icon("turn")
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(380, 380)
		col.add_child(pic)
	col.add_child(UiKit.label("Turn your phone", 120, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UiKit.label("Habulan plays sideways", 64, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
