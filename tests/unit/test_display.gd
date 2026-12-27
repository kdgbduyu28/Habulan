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
