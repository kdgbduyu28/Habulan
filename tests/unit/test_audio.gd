extends GutTest
## Audio events (Polish Task 1): every Audio.sfx event used in scripts/ maps to a real file in
## assets/audio/sfx, and the footstep cadence. Nothing is played.

const CALL := "Audio\\.sfx(?:_at)?\\(\\s*\"([A-Za-z0-9_]+)\""


## Every .gd file under `dir`, recursively.
func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var path := dir.path_join(f)
		if d.current_is_dir():
			if not f.begins_with("."):
				out.append_array(_scripts(path))
		elif f.ends_with(".gd"):
			out.append(path)
		f = d.get_next()
	d.list_dir_end()
	return out


func test_sfx_map_has_every_event() -> void:
	var re := RegEx.new()
	assert_eq(re.compile(CALL), OK)
	var events: Dictionary = {}
	for path in _scripts("res://scripts"):
		var text := FileAccess.get_file_as_string(path)
		for m in re.search_all(text):
			if not m.get_string(1).ends_with("_"):  # "step_" + ground and the like are checked below
				events[m.get_string(1)] = path
	assert_gt(events.size(), 25, "the call sites are found (%d events)" % events.size())
	for ev in ["swing", "swing_heavy", "lid_throw", "lid_catch", "shot", "card", "dodge",
			"block", "timed_block", "timed_ring", "hurt", "death", "screech",
			"screech_rasp", "enemy_hit", "enemy_swing", "fight_start", "fight_won", "land", "jump", "skid", "heart", "enemy_die", "pickup", "coin", "chest", "checkpoint",
			"gate", "lantern_lit", "quest_done", "page"]:
		assert_true(events.has(ev), "'%s' is played somewhere" % ev)
	for ev in events:
		_assert_files(ev, str(events[ev]))
	for ev in Audio.SFX_MAP:
		_assert_files(ev, "SFX_MAP")
	for ev in Audio.TAKES:
		_assert_files(ev, "TAKES")
	for kind in Enemy.voices():
		_assert_files(str(Enemy.voices()[kind][0]), "Enemy.voices")
	for ev in WorldPacks.dict("sounds"):
		_assert_files(ev, "WorldPack.sounds")
	for ground in ["grass", "dirt", "wood", "stone"]:
		_assert_files("step_" + ground, "Footsteps.surface")
	for spell in ["reveal", "gust", "ward", "spark"]:
		_assert_files("spell_" + spell, "TeksKit")
	for track in Audio.MUSIC_MAP:
		var mp := Audio.MUSIC_DIR + str(Audio.MUSIC_MAP[track]) + ".ogg"
		assert_true(ResourceLoader.exists(mp), "music '%s' -> %s exists" % [track, mp])


func test_footstep_cadence() -> void:
	assert_false(Footsteps.due(0.0, true))
	assert_false(Footsteps.due(0.31, true), "running: not before 0.32 s")
	assert_true(Footsteps.due(0.32, true), "running: every 0.32 s")
	assert_false(Footsteps.due(0.32, false), "walking is slower")
	assert_false(Footsteps.due(0.44, false))
	assert_true(Footsteps.due(0.45, false), "walking: every 0.45 s")
	assert_true(Footsteps.due(2.0, false))


func _assert_files(ev: String, where: String) -> void:
	var files := Audio.files_of(ev)
	assert_gt(files.size(), 0, ev)
	for path in files:
		assert_true(ResourceLoader.exists(path), "'%s' (%s) -> %s exists" % [ev, where, path])


func test_every_enemy_has_a_voice() -> void:
	for kind: String in Db.enemies():
		if not ["nest"].has(str(Db.enemy(kind).get("brain", ""))):
			assert_true(Enemy.voices().has(kind), kind)


func test_takes_never_repeat_back_to_back() -> void:
	var last := ""
	for i in 60:
		var t := Audio.pick_take("whoosh")
		assert_ne(t, last)
		last = t
	assert_eq(Audio.pick_take("ui_click"), "ui_click", "a sound with one take is itself")


func test_drums_and_beds_exist() -> void:
	for kind in ["fight", "boss"]:
		assert_true(ResourceLoader.exists(Audio.MUSIC_DIR + kind + ".wav"), kind)
	for bed in Audio.BEDS:
		assert_true(ResourceLoader.exists(Audio.AMBIENCE_DIR + bed + ".wav"), bed)


func test_footstep_surfaces() -> void:
	var l := LevelLayout.new()
	l.theme = "forest"
	assert_eq(Footsteps.surface(l, Vector3.ZERO), "grass")
	l.theme = "burrow"
	assert_eq(Footsteps.surface(l, Vector3.ZERO), "dirt")
	l.theme = "shrine"
	assert_eq(Footsteps.surface(l, Vector3.ZERO), "stone")
	assert_eq(Footsteps.surface(null, Vector3.ZERO), "stone")


func test_every_mood_has_its_own_mix_and_calls() -> void:
	var seen := []
	var moods := WorldPacks.dict("moods", Moods.MOODS)
	for id in moods:
		var m: Dictionary = moods[id]
		for bed in m.beds:
			assert_true(Audio.BEDS.has(bed), "%s: %s" % [id, bed])
		assert_gt((m.beds as Dictionary).size(), 2, "%s is layered" % id)
		assert_does_not_have(seen, m.beds, "%s sounds like nowhere else" % id)
		seen.append(m.beds)
		for c in m.calls:
			assert_true(Ambience.CALLS.has(c), c)
			_assert_files(c, id)


func test_insects_hush_near_a_fight_and_wind_does_not() -> void:
	for t in [0.0, 7.0, 40.0]:
		assert_almost_eq(Audio.bed_gain("insects", t, 1.0), Audio.bed_gain("insects", t, 0.0) * Audio.HUSH, 0.001)
		assert_eq(Audio.bed_gain("wind", t, 1.0), Audio.bed_gain("wind", t, 0.0))
		assert_between(Audio.bed_gain("wind", t, 0.0), 1.0 - Audio.BED_BREATH - 0.001, 1.0)
