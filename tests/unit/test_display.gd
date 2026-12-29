extends GutTest
## Graphics settings applied live, the moon light's shadows, audio volumes, the FPS counter and
## the "Turn your phone" overlay.


func after_each() -> void:
	Display.handheld = false
	Display.update_turn(Vector2i(1280, 720))
	Display.apply_settings(SaveGame.SETTINGS_DEFAULTS)
	Audio.apply_settings(SaveGame.SETTINGS_DEFAULTS)


func _with(changes: Dictionary) -> Dictionary:
	var s := SaveGame.SETTINGS_DEFAULTS.duplicate(true)
	s.merge(changes, true)
	return s


func test_graphics_settings_reach_the_viewport() -> void:
	var root := get_tree().root
	Display.apply_settings(_with({"render_scale": 0.7, "antialias": "4x", "fps_limit": "60", "show_fps": true}))
	assert_almost_eq(root.scaling_3d_scale, 0.7, 0.001)
	assert_eq(root.msaa_3d, Viewport.MSAA_4X)
	assert_eq(Engine.max_fps, 60)
	assert_true(Display.fps_visible())
	Display.apply_settings(_with({"render_scale": 0.1, "antialias": "off"}))
	assert_almost_eq(root.scaling_3d_scale, 0.5, 0.001, "never below half")
	assert_eq(root.msaa_3d, Viewport.MSAA_DISABLED)
	assert_eq(Engine.max_fps, 0, "off = no limit")
	assert_false(Display.fps_visible())


func test_auto_antialias_only_where_cheap() -> void:
	assert_eq(Display.msaa_for("auto", true), Viewport.MSAA_2X)
	assert_eq(Display.msaa_for("auto", false), Viewport.MSAA_DISABLED)
	assert_eq(Display.msaa_for("2x", false), Viewport.MSAA_2X)


func test_shadow_level() -> void:
	for q in ["low", "high"]:
		Display.apply_settings(_with({"quality": q}))
		assert_eq(Display.shadow_level(), q, "auto follows the profile")
	Display.apply_settings(_with({"quality": "high", "shadows": "off"}))
	assert_eq(Display.shadow_level(), "off")


func test_moon_follows_the_setting_live() -> void:
	var nodes := WorldSky.build(Moods.MOODS["dusk"])
	for n in nodes:
		add_child_autofree(n)
	var moon := nodes[1] as DirectionalLight3D
	Display.apply_settings(_with({"quality": "high"}))
	assert_true(moon.shadow_enabled)
	assert_eq(moon.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	assert_eq(moon.directional_shadow_max_distance, 42.0)
	Display.apply_settings(_with({"quality": "low"}))
	assert_eq(moon.directional_shadow_mode, DirectionalLight3D.SHADOW_ORTHOGONAL)
	assert_eq(moon.directional_shadow_max_distance, 30.0)
	Display.apply_settings(_with({"quality": "high", "shadows": "off"}))
	assert_false(moon.shadow_enabled, "off, without rebuilding the level")


func test_volumes() -> void:
	Audio.apply_settings(_with({"music_vol": 0.5, "sfx_vol": 0.0}))
	var music := AudioServer.get_bus_index(Audio.MUSIC_BUS)
	var sfx := AudioServer.get_bus_index(Audio.SFX_BUS)
	assert_almost_eq(AudioServer.get_bus_volume_db(music), linear_to_db(0.5), 0.01)
	assert_false(AudioServer.is_bus_mute(music))
	assert_true(AudioServer.is_bus_mute(sfx), "0 is silent")
	Audio.ambience_level("night", 0.5)
	assert_eq(str((Audio._beds["night"].player as AudioStreamPlayer).bus), Audio.SFX_BUS,
			"the night sounds follow the effects volume")
	Audio.ambience({})
	assert_eq(str(Audio._music_a.bus), Audio.MUSIC_BUS)


func test_turn_your_phone() -> void:
	Display.handheld = false
	Display.update_turn(Vector2i(600, 900))
	assert_false(Display.turn_visible(), "a tall desktop window is left alone")
	Display.handheld = true
	Display.update_turn(Vector2i(390, 844))
	assert_true(Display.turn_visible(), "an upright phone")
	Display.update_turn(Vector2i(844, 390))
	assert_false(Display.turn_visible(), "gone once turned")


func test_the_frame_rate_to_aim_for() -> void:
	assert_eq(Display.target_fps(120.0, 0), 60.0)
	assert_eq(Display.target_fps(50.0, 0), 50.0)
	assert_eq(Display.target_fps(60.0, 30), 30.0)
	assert_eq(Display.target_fps(-1.0, 0), 60.0, "a screen that doesn't say")


func test_phones_start_on_low() -> void:
	var was: bool = Display.handheld
	Display.handheld = true
	assert_eq(Display.default_profile(), "low")
	Display.handheld = was


func test_the_counter_says_what_is_slow() -> void:
	assert_eq(Display.fps_text(52, 41.4, 318, 0.85), "52 FPS   slowest 41 ms   318 draws   85% sharp")


## A level in the tree, for what only happens in one.
func _in_a_level() -> void:
	var n := Node.new()
	n.add_to_group("level")
	add_child_autofree(n)


func _play(fps: float, seconds: float) -> void:
	for i in int(fps * seconds):
		Display._watch(1.0 / fps)
	Display._apply_limit()


## A phone whose frames take `full` ms at full sharpness, two thirds of it for the pixels.
func _play_phone(full: float, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		var sharp := get_tree().root.scaling_3d_scale
		var ms := full * (0.33 + 0.67 * sharp * sharp)
		var real := maxf(ms / 1000.0, 1.0 / Engine.max_fps if Engine.max_fps > 0 else 1.0 / 60.0)
		Display._watch(real)
		Display._apply_limit()
		t += real


func test_a_phone_that_cannot_keep_up_holds_30() -> void:
	_in_a_level()
	Display.handheld = true
	Display.apply_settings(_with({}))
	_play_phone(42.0, 20.0)  # 24 FPS at full, 42 at the lowest
	assert_eq(Engine.max_fps, 30)
	var low := get_tree().root.scaling_3d_scale
	_play_phone(42.0, 90.0)
	assert_eq(Engine.max_fps, 30, "and keeps it")
	assert_gt(get_tree().root.scaling_3d_scale, low, "sharper again with the time that frees")
	Display.apply_settings(_with({"steady_pace": false}))
	assert_eq(Engine.max_fps, 0)
	_play_phone(42.0, 30.0)
	assert_eq(Engine.max_fps, 0, "turned off in the settings")


func test_30_is_held_when_the_pixels_are_not_to_blame() -> void:
	_in_a_level()
	Display.handheld = true
	Display.apply_settings(_with({}))
	_play(40.0, 20.0)
	assert_eq(Engine.max_fps, 30)
	assert_eq(get_tree().root.scaling_3d_scale, 1.0, "a plainer picture gained nothing, so it is whole")


func test_30_is_not_held_where_it_would_not_help() -> void:
	_in_a_level()
	Display.handheld = true
	for fps in [30.0, 50.0, 60.0]:
		Display.apply_settings(_with({}))
		_play(fps, 30.0)
		assert_eq(Engine.max_fps, 0, "%d FPS" % fps)
	Display.handheld = false
	Display.apply_settings(_with({}))
	_play(40.0, 30.0)
	assert_eq(Engine.max_fps, 0, "a computer")


func test_the_hold_is_for_levels_and_respects_a_lower_limit() -> void:
	Display.handheld = true
	Display.apply_settings(_with({"fps_limit": "60"}))
	Display._pace.holding = true
	Display._apply_limit()
	assert_eq(Engine.max_fps, 60, "no level: the player's own limit")
	_in_a_level()
	Display._apply_limit()
	assert_eq(Engine.max_fps, 30)
