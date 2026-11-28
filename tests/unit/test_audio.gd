extends GutTest
## Audio events (Polish Task 1): every Audio.sfx event used in scripts/ maps to a real file in
## assets/audio/sfx, and the footstep cadence. Nothing is played.

const CALL := "Audio\\.sfx\\(\\s*\"([A-Za-z0-9_]+)\""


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
			events[m.get_string(1)] = path
	assert_gt(events.size(), 25, "the call sites are found (%d events)" % events.size())
	for ev in ["swing", "swing_heavy", "lid_throw", "lid_catch", "shot", "card", "spell", "dodge",
			"block", "timed_block", "timed_ring", "hurt", "death", "step", "windup", "screech",
			"screech_rasp", "enemy_hit", "enemy_die", "pickup", "coin", "chest", "checkpoint",
			"gate", "lantern_lit", "quest_done", "page"]:
		assert_true(events.has(ev), "'%s' is played somewhere" % ev)
	for ev in events:
		var file := str(Audio.SFX_MAP.get(ev, ev))
		var path := Audio.SFX_DIR + file + ".ogg"
		assert_true(ResourceLoader.exists(path), "'%s' (%s) -> %s exists" % [ev, events[ev], path])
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
