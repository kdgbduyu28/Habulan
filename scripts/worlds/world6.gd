extends WorldPack
## World 6, the Realm of Darkness, and what comes after it
## (docs/superpowers/specs/2026-12-24-habulan-worlds-3-6-design.md).

const TREES := ["burnt_tree", "burnt_tall", "burnt_tree", "obsidian"]
const UNDER := ["thorns", "ash_grass", "pebbles", "cinders"]
const FLOOR := ["ash_grass", "cinders", "ash_grass", "bone_pile", "dusk_bloom"]
## Boss-and-elite patches, seals and slabs a level may hold, checked in `check`.
const SEAL_ROOM := 2
## Metres from the camera at which a creature is no longer drawn.
const FAR_FOE := 48.0


func themes() -> Dictionary:
	return {"ash": {"base": "forest", "mood": "ash_plain"}, "citadel": {"base": "shrine", "mood": "citadel"}}


func moods() -> Dictionary:
	return {
		"ash_plain": _mood({}),
		"lava_road": _mood({"zenith": "#241422", "mid": "#6a2a2a", "horizon": "#ff8a4a", "cloud": "#4a2a30", "fog": "#6a3430", "fog_begin": 18.0, "fog_end": 84.0,
				"light": "#ffc49a", "light_yaw": 170.0, "light_up": 32.0, "ambient": "#86606a", "grass_a": "#544446", "grass_b": "#6e5650", "dirt": "#8a6a5c",
				"tint": "#ffe8dc", "beds": {"river": 0.35, "wind": 0.5, "dread": 0.35}, "calls": ["pebbles", "creak"], "cliffs": 0.7}),
		"six_seals": _mood({"zenith": "#1a1640", "mid": "#4c3a78", "horizon": "#e08aa8", "cloud": "#54487c", "fog": "#584a78", "fog_begin": 22.0, "fog_end": 92.0,
				"light": "#e8d8ff", "ambient": "#7c70a4", "grass_a": "#4e4a5e", "grass_b": "#68607a", "dirt": "#8c8098", "tint": "#f2ecff",
				"beds": {"shimmer": 0.35, "wind": 0.4, "dread": 0.3}, "calls": ["chime", "creak"], "fireflies": 10, "cliffs": 0.4}),
		"barracks": _mood({"zenith": "#1c2238", "mid": "#46506e", "horizon": "#c0a090", "cloud": "#565c74", "cover": 0.85, "fog": "#5a5f78", "fog_begin": 15.0, "fog_end": 74.0,
				"light": "#dfe4f4", "ambient": "#747c98", "grass_a": "#5c5450", "grass_b": "#746a62", "dirt": "#84786e", "tint": "#eef0fa",
				"beds": {"wind": 0.6, "machine": 0.2, "dread": 0.3}, "calls": ["creak", "howl"], "cliffs": 0.45}),
		"citadel": _mood({"zenith": "#140f26", "mid": "#33265a", "horizon": "#7a4a8c", "fog": "#3e3060", "fog_begin": 16.0, "fog_end": 66.0, "light": "#e6dcff",
				"light_energy": 1.0, "ambient": "#786ca0", "grass_a": "#4c4458", "grass_b": "#5e546c", "dirt": "#7a7088", "leaves": 0, "tint": "#efe8ff",
				"beds": {"cave": 0.4, "shimmer": 0.3, "dread": 0.4}, "calls": ["creak", "chime"]}),
		"night_throne": _mood({"zenith": "#1a0f30", "mid": "#5a2a68", "horizon": "#ff8fa8", "cloud": "#5a3a70", "fog": "#66406c", "fog_begin": 24.0, "fog_end": 96.0,
				"light": "#ffe0ea", "light_energy": 1.4, "ambient": "#8f7cae", "moon": "#ff9ac0", "moon_size": 0.26, "grass_a": "#6c6478", "grass_b": "#847a90",
				"dirt": "#9c90a6", "tint": "#fff0fa", "beds": {"dread": 0.7, "wind": 0.4, "shimmer": 0.2}, "calls": ["howl"], "stars": 0.5, "cliffs": 0.8, "far": "none", "cover": 0.45, "under": ["ash_grass", "pebbles"], "floor": ["ash_grass", "bone_pile"]}),
		"first_light": _mood({"zenith": "#4f86c0", "mid": "#f0b8a0", "horizon": "#ffe6a8", "cloud": "#ffd8c0", "fog": "#f0c8a8", "fog_begin": 30.0, "fog_end": 130.0,
				"light": "#fff0c8", "light_energy": 1.5, "light_yaw": 95.0, "light_up": 22.0, "ambient": "#a8a0b8", "moon": "#fff4d0", "moon_size": 0.2,
				"grass_a": "#6c7a56", "grass_b": "#8c9462", "leaves": 0, "tint": "#fffaf0", "beds": {"wind": 0.3, "canopy": 0.4}, "calls": ["nightbird"], "cover": 0.35,
				"far": "none"}),
	}


## Ash under a low burnt sky, with `over` changed.
static func _mood(over: Dictionary) -> Dictionary:
	var m := {
		"zenith": "#33304a", "mid": "#8a6468", "horizon": "#ffb27a", "mountain": "#4a3a4a",
		"cloud": "#6a545c", "moon": "#ff9a6a", "moon_yaw": 150.0, "moon_up": 14.0, "moon_size": 0.2,
		"stars": 0.0, "cover": 0.72, "volcano_yaw": 95.0,
		"light": "#ffdcb8", "light_energy": 1.25, "light_yaw": 205.0, "light_up": 38.0,
		"ambient": "#8a7c90", "ambient_energy": 1.2, "fog": "#94727a", "fog_begin": 20.0, "fog_end": 90.0,
		"grass_a": "#5e5654", "grass_b": "#7a6e66", "dirt": "#968278", "tint": "#fff2ea",
		"deep": "#2a1a30", "shallow": "#5a4464", "foam": "#d8c8e0",
		"fireflies": 0, "leaves": 14, "eyes": 0, "dead": 0.0, "birds": false,
		"beds": {"wind": 0.6, "dread": 0.25}, "calls": ["creak", "pebbles", "howl"],
		"trees": TREES, "under": UNDER, "floor": FLOOR, "cliffs": 0.45, "far": "burnt_far",
	}
	m.merge(over, true)
	return m


func object_types() -> PackedStringArray:
	return ["lava", "seal", "corruption", "seal_point", "guide", "relic"]


func decor_types() -> PackedStringArray:
	return ["fallen_king", "dark_gate", "war_banner", "barrack_tent", "dark_throne", "spirit_cage", "chain_post", "citadel_far", "dark_brazier", "court_ring"]


func solid_decor() -> PackedStringArray:
	return ["fallen_king", "barrack_tent", "dark_throne", "citadel_far"]


func walkable_types() -> PackedStringArray:
	return ["seal", "seal_point", "guide", "relic"]


func source_types() -> PackedStringArray:
	return ["seal", "corruption"]


func sink_types() -> PackedStringArray:
	return ["guide"]


func boss_kinds() -> PackedStringArray:
	return ["hari"]


func make_object(l: LevelLayout, m: Dictionary, pos: Vector3, _fh: int) -> Node3D:
	match str(m.type):
		"lava":
			var v := LavaField.new()
			v.setup(l, m, pos)
			return v
		"seal":
			var s := DarkSeal.new()
			s.setup(m)
			return s
		"corruption":
			var c := Corruption.new()
			c.setup(l, m, pos)
			return c
		"seal_point":
			var p := SealPoint.new()
			p.setup(m)
			return p
		"guide":
			var g := SpiritGuide.new()
			g.setup(m)
			return g
		"relic":
			var r := Relic.new()
			r.setup(m)
			return r
	return null


func make_decor(_l: LevelLayout, m: Dictionary, span: float) -> Node3D:
	match str(m.type):
		"dark_brazier":
			return W6Look.dark_brazier()
		"dark_throne":
			var n := Landmarks.build(m, span, Color.WHITE)
			n.add_child(Landmarks._light(Vector3(0, 3.5, 1.5), W6Look.VIOLET, 9.0, 1.3))
			return n
	return null


func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return W6Look.draw_landmark(pen, rng, kind)


func draw_plant(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return W6Look.draw(pen, rng, kind)


func big_plants() -> PackedStringArray:
	return ["burnt_tree", "burnt_tall", "obsidian"]


func plant_glow() -> Dictionary:
	return {"cinders": 0.35, "dusk_bloom": 0.4}


func make_enemy(brain: String) -> Enemy:
	match brain:
		"corrupt":
			return Corrupted.new()
		"archer":
			return VoidArcher.new()
		"guard":
			return ShadowGuard.new()
		"warden":
			return SealWarden.new()
		"boss_hari":
			return Hari.new()
	return null


func make_look(kind: String, def: Dictionary) -> EnemyLook:
	match str(def.get("brain", "")):
		"corrupt":
			var c := CorruptedLook.new()
			c.husk = kind == "corrupted_husk"
			return c
		"archer":
			return ArcherLook.new()
		"guard":
			return GuardLook.new()
		"warden":
			return WardenLook.new()
		"boss_hari":
			return HariLook.new()
	return null


func voices() -> Dictionary:
	return {"corrupted_imp": ["voice_corrupt", 1.25], "corrupted_husk": ["voice_corrupt", 0.75], "void_archer": ["voice_void", 1.0],
			"shadow_guard": ["voice_guard", 1.0], "seal_warden": ["voice_guard", 0.7], "hari": ["voice_hari", 1.0]}


func sounds() -> Dictionary:
	return {"dark_burst": 3, "lava_hiss": 2, "heart_hit": 2, "wither": 2, "seal_wake": 1, "seal_hit": 2, "seal_break": 2, "arrow": 3, "shield": 3,
			"voice_corrupt": 2, "voice_void": 2, "voice_guard": 2, "voice_hari": 2}


func tells() -> PackedStringArray:
	return ["wind_blades", "wind_cleave", "wind_rise", "wind_dash", "corrupt"]


func busy_states() -> PackedStringArray:
	return ["wind_blades", "blades", "wind_cleave", "cleave", "wind_rise", "rise", "wind_dash", "dash", "summon", "corrupt", "fallen"]


func speaker_tags() -> Dictionary:
	return {"hari": "red"}


func clear_grants() -> Dictionary:
	return {"6-4": "citadel_key"}


func playtime() -> Dictionary:
	return {"6-1": [9, 15], "6-2": [9, 15], "6-3": [10, 17], "6-4": [10, 17], "6-D": [9, 16], "6-B": [3, 6]}


static func _at(m: Dictionary) -> Vector2i:
	var a: Array = m.get("at", [0, 0])
	return Vector2i(int(a[0]), int(a[1]))


## The cells beside a seal or a heart (and its own), where standing is enough to deal with it.
static func _touches(reached: Dictionary, c: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if reached.has(c + Vector2i(dx, dy)):
				return true
	return false


## Seals and hearts can be dealt with by any hero who gets to them.
func activate(l: LevelLayout, _puzzle: Dictionary, reached: Dictionary, active: Dictionary) -> bool:
	var changed := false
	for m in l.markers_of("seal") + l.markers_of("corruption"):
		var id := str(m.get("id", ""))
		if active.has(id):
			continue
		var c := _at(m)
		if str(m.type) == "corruption":
			var h: Array = m.get("heart", [])
			if h.size() != 2:
				continue
			c = Vector2i(int(h[0]), int(h[1]))
		if _touches(reached, c):
			active[id] = true
			changed = true
	return changed


func check(l: LevelLayout, out: PackedStringArray) -> PackedStringArray:
	var bad := PackedStringArray()
	for m in l.markers_of("lava"):
		for c in LayoutValidator.marker_cells(m):
			if l.is_walkable(c.x, c.y):
				bad.append("lava '%s' covers [%d, %d], which is floor" % [str(m.id), c.x, c.y])
	for m in l.markers_of("corruption"):
		for c in LayoutValidator.marker_cells(m):
			if not l.is_walkable(c.x, c.y):
				bad.append("corruption '%s' covers [%d, %d], which is not floor" % [str(m.id), c.x, c.y])
		var h: Array = m.get("heart", [])
		if not bool(m.get("boss", false)) and (h.size() != 2 or not l.is_walkable(int(h[0]), int(h[1]))):
			bad.append("corruption '%s' needs a `heart` on floor" % str(m.id))
	for m in l.markers_of("seal"):
		var at := _at(m)
		if not DarkSeal.TRIALS.has(str(m.get("trial", ""))):
			bad.append("seal '%s' has no such trial" % str(m.id))
		if str(m.get("trial", "")) == "fight" and (m.get("foes", []) as Array).is_empty():
			bad.append("seal '%s' has nobody to fight" % str(m.id))
		for dy in range(-SEAL_ROOM, SEAL_ROOM + 1):
			for dx in range(-SEAL_ROOM, SEAL_ROOM + 1):
				if not l.is_walkable(at.x + dx, at.y + dy):
					bad.append("seal '%s' needs clear floor around it ([%d, %d])" % [str(m.id), at.x + dx, at.y + dy])
	for m in l.markers_of("enemy"):
		if str(m.get("kind", "")) == "hari" and l.markers_of("seal_point").size() != 3:
			bad.append("Hari ng Kadiliman needs exactly three seal points")
	return bad


func on_level_ready(level: Level) -> void:
	DawnTrials.apply(level)
	# These levels are wide open and full: creatures lost in the haze are not drawn.
	if level.layout.width > 48:
		for g in level._enemies.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = FAR_FOE
	if level.layout.theme == "citadel":
		Ramparts.build(level.layout, level.world)
