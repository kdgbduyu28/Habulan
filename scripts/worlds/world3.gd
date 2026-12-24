extends WorldPack
## World 3, the Tikbalang Mountains: wind (docs/superpowers/specs/2026-12-24-habulan-worlds-3-6-design.md).

const PINES := ["pine", "pine", "pine_tall", "rock_spire"]
const UNDER := ["cogon", "fern", "pebbles", "bush"]
const FLOOR := ["grass", "cogon", "grass", "everlasting", "pebbles"]


func themes() -> Dictionary:
	return {"mountain": {"base": "forest", "mood": "dawn_peaks"}, "summit": {"base": "shrine", "mood": "summit"}}


func moods() -> Dictionary:
	return {
		"dawn_peaks": _mood({}),
		"falls": _mood({"zenith": "#3f7fa8", "mid": "#8fc0cc", "horizon": "#d8ead8", "fog": "#a8ccd0", "fog_begin": 14.0, "fog_end": 74.0,
				"grass_a": "#3f7050", "grass_b": "#5c8c56", "light": "#f4fbff", "ambient": "#7aa4b8", "cover": 0.62, "tint": "#ecfff8",
				"beds": {"wind": 0.4, "canopy": 0.4, "river": 0.5}, "trees": ["pine", "pine_tall", "bamboo", "rock_spire"], "under": ["fern", "gabi", "bush", "pebbles"],
				"floor": ["grass", "fern", "grass", "flowers", "pebbles"], "cliffs": 0.3}),
		"high_camp": _mood({"zenith": "#4a5a9c", "mid": "#c98a78", "horizon": "#ffd08a", "fog": "#d8a888", "light": "#ffd9a0", "moon": "#fff0c0",
				"moon_yaw": 285.0, "light_yaw": 150.0, "light_up": 30.0, "ambient": "#8a7a9c", "tint": "#fff0dc", "beds": {"wind": 0.45, "canopy": 0.3, "insects": 0.3}, "cliffs": 0.3}),
		"gale": _mood({"zenith": "#28405e", "mid": "#56748c", "horizon": "#a8bcc0", "cloud": "#7c909c", "cover": 0.82, "fog": "#7f96a0", "fog_begin": 13.0,
				"fog_end": 70.0, "light": "#dcecf4", "light_energy": 1.05, "ambient": "#6a8496", "grass_a": "#47604e", "grass_b": "#677c56", "leaves": 26,
				"tint": "#e4f0f4", "beds": {"wind": 1.0, "canopy": 0.25, "dread": 0.15}, "calls": ["creak", "voice_harrier", "pebbles"], "cliffs": 0.55}),
		"summit": _mood({"zenith": "#1d2c52", "mid": "#4c628c", "horizon": "#b8a8a0", "fog": "#4e6080", "fog_begin": 14.0, "fog_end": 62.0, "light": "#e4ecff",
				"light_energy": 1.0, "ambient": "#6474a0", "grass_a": "#4a5a58", "grass_b": "#5c6c60", "dirt": "#8a8078", "leaves": 0, "tint": "#e6ecff",
				"beds": {"wind": 0.7, "cave": 0.3, "shimmer": 0.2}, "calls": ["creak", "pebbles", "chime"]}),
		"storm_peak": _mood({"zenith": "#141a38", "mid": "#3c3a64", "horizon": "#f09a6a", "cloud": "#5a5078", "cover": 0.74, "fog": "#5a4a68", "fog_begin": 18.0,
				"fog_end": 82.0, "light": "#ffd2b0", "light_energy": 1.35, "ambient": "#7a78ac", "grass_a": "#5c6858", "grass_b": "#7c7660", "leaves": 30,
				"tint": "#ffeae0", "beds": {"wind": 0.95, "canopy": 0.3, "dread": 0.5}, "calls": ["howl", "creak"], "cliffs": 0.8, "far": "none"}),
	}


## A clear dawn over the ridges, with `over` changed.
static func _mood(over: Dictionary) -> Dictionary:
	var m := {
		"zenith": "#35609c", "mid": "#9cb4c8", "horizon": "#ffd2a0", "mountain": "#5a7090",
		"cloud": "#ffe2c8", "moon": "#fff3cc", "moon_yaw": 95.0, "moon_up": 16.0, "moon_size": 0.12,
		"stars": 0.0, "cover": 0.5, "volcano_yaw": 140.0,
		"light": "#ffe6c0", "light_energy": 1.3, "light_yaw": 215.0, "light_up": 36.0,
		"ambient": "#7f92b4", "ambient_energy": 1.2, "fog": "#c0b8b4", "fog_begin": 22.0, "fog_end": 105.0,
		"grass_a": "#5f7a44", "grass_b": "#86944e", "dirt": "#a08460", "tint": "#fff6e8",
		"deep": "#1f4a64", "shallow": "#5a98a8", "foam": "#f0fbff",
		"fireflies": 0, "leaves": 16, "eyes": 0, "dead": 0.02,
		"beds": {"wind": 0.6, "canopy": 0.35, "insects": 0.2}, "calls": ["nightbird", "voice_harrier", "creak", "pebbles"],
		"trees": PINES, "under": UNDER, "floor": FLOOR, "cliffs": 0.42, "far": "pine_far",
	}
	m.merge(over, true)
	return m


func object_types() -> PackedStringArray:
	return ["wind", "swing_bridge", "crumble", "fog_bank", "hook", "standing_stone", "clue"]


func decor_types() -> PackedStringArray:
	return ["menhir", "horse_statue", "stone_arch", "waterfall", "cairn", "prayer_flags"]


func solid_decor() -> PackedStringArray:
	return ["menhir", "horse_statue", "waterfall"]


func walkable_types() -> PackedStringArray:
	return ["hook", "standing_stone", "clue"]


func sink_types() -> PackedStringArray:
	return ["swing_bridge"]


func item_routes() -> Dictionary:
	return {"hook": HookAnchor.ITEM}


func boss_kinds() -> PackedStringArray:
	return ["tikbalang"]


func make_object(l: LevelLayout, m: Dictionary, pos: Vector3, _fh: int) -> Node3D:
	match str(m.type):
		"wind":
			var w := WindZone.new()
			w.setup(l, m, pos)
			return w
		"swing_bridge":
			var b := SwingBridge.new()
			b.setup(l, m, pos)
			return b
		"crumble":
			var c := CrumbleSlab.new()
			c.setup(l, m, pos)
			return c
		"fog_bank":
			var f := FogBank.new()
			f.setup(l, m)
			return f
		"hook":
			var h := HookAnchor.new()
			h.setup(l, m)
			return h
		"standing_stone":
			var s := StandingStone.new()
			s.setup(m)
			return s
		"clue":
			var clue := Clue.new()
			clue.setup(m)
			return clue
	return null


func make_decor(_l: LevelLayout, m: Dictionary, span: float) -> Node3D:
	match str(m.type):
		"waterfall":
			return MountainLook.waterfall(span)
		"cairn":
			var n := Landmarks.build(m, span, Color.WHITE)
			n.add_child(Landmarks._light(Vector3(0, 1.5, 0), Color("#ffcf7a"), 6.0, 1.2))
			return n
	return null


func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return MountainLook.draw_landmark(pen, rng, kind)


func draw_plant(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return MountainLook.draw(pen, rng, kind)


func big_plants() -> PackedStringArray:
	return ["pine", "pine_tall", "rock_spire"]


func make_enemy(brain: String) -> Enemy:
	match brain:
		"harrier":
			return RidgeHarrier.new()
		"sentry":
			return StoneSentry.new()
		"wind":
			return WindWisp.new()
		"charger":
			return HornedCharger.new()
		"boss_tikbalang":
			return Tikbalang.new()
	return null


func make_look(_kind: String, def: Dictionary) -> EnemyLook:
	match str(def.get("brain", "")):
		"harrier":
			return HarrierLook.new()
		"sentry":
			return SentryLook.new()
		"wind":
			return WispLook.new()
		"charger":
			return ChargerLook.new()
		"boss_tikbalang":
			return TikbalangLook.new()
	return null


func voices() -> Dictionary:
	return {"ridge_harrier": ["voice_harrier", 1.0], "stone_sentry": ["voice_sentry", 1.0], "wind_wisp": ["voice_wisp", 1.25],
			"horned_charger": ["voice_brute", 0.8], "tikbalang": ["neigh", 1.0]}


func sounds() -> Dictionary:
	return {"gust_blow": 3, "bell": 2, "neigh": 2, "hoof": 4, "voice_harrier": 2, "voice_sentry": 2}


func tells() -> PackedStringArray:
	return ["wake", "wind_charge", "wind_kick", "turn", "howl"]


func busy_states() -> PackedStringArray:
	return ["wake", "fade", "wind_charge", "charge", "turn", "wind_kick", "kick", "howl"]


func speaker_tags() -> Dictionary:
	return {"tikbalang": "red"}


func clear_grants() -> Dictionary:
	return {"3-4": "summit_key"}


func playtime() -> Dictionary:
	return {"3-1": [8, 13], "3-2": [8, 14], "3-3": [10, 16], "3-4": [10, 16], "3-D": [8, 14], "3-B": [3, 5]}


## Crumbling rock is floor until it is stood on, and it grows back; a swing bridge is floor once
## everything that turns it is on.
func overrides(l: LevelLayout, _puzzle: Dictionary, active: Dictionary, _opts: Dictionary) -> Dictionary:
	var out := {}
	for m in l.markers_of("crumble") + l.markers_of("swing_bridge"):
		if str(m.type) == "swing_bridge" and not active.has(str(m.get("id", ""))):
			continue
		for c in LayoutValidator.marker_cells(m):
			out[c] = {"piece": "floor", "h": int(m.get("h", 0)), "dir": ""}
	return out


func check(l: LevelLayout, out: PackedStringArray) -> PackedStringArray:
	var bad := PackedStringArray()
	for m in l.markers_of("crumble") + l.markers_of("swing_bridge"):
		for c in LayoutValidator.marker_cells(m):
			if l.is_walkable(c.x, c.y):
				bad.append("%s '%s' covers [%d, %d], which is already floor" % [str(m.type), str(m.id), c.x, c.y])
	for m in l.markers_of("swing_bridge"):
		if not l.links.any(func(p: Variant) -> bool: return str((p as Array)[1]) == str(m.id)):
			bad.append("swing bridge '%s' has nothing to turn it" % str(m.id))
	for m in l.markers_of("wind"):
		if LayoutValidator.marker_cells(m).is_empty() or not WindZone.DIRS.has(str(m.get("dir", ""))):
			bad.append("wind '%s' needs `cells` and a `dir`" % str(m.id))
		if float(m.get("speed", 3.0)) > 4.0 and float(m.get("off", 0.0)) < 2.0:
			bad.append("wind '%s' is too strong to blow without a lull" % str(m.id))
	return bad
