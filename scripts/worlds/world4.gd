extends WorldPack
## World 4, Kapre's Territory: a night forest of giants, half of it burnt. See WorldPack for the hooks.

const WOOD := ["giant_a", "giant_b", "strangler", "giant_a"]
const BURNT := ["charred", "charred", "charred", "giant_a"]
const UNDER := ["anahaw", "fern", "root_hump", "anahaw"]
const FLOOR := ["glow_fern", "fern", "grass_tuft", "root_hump"]
## These levels are wide and full, and a foe is a couple of dozen small meshes: far off, only its
## big shapes are drawn, and past FAR_FOE nothing (the haze has it by then).
const NEAR_BITS := 22.0
const FAR_FOE := 46.0


func themes() -> Dictionary:
	return {
		"kapre_wood": {"base": "forest", "mood": "tree_gate"},
		"sanctuary": {"base": "forest", "mood": "sanctuary"},
	}


func moods() -> Dictionary:
	return {
		"tree_gate": _mood({}),
		"firefly_dark": _mood({"zenith": "#04060f", "mid": "#081622", "horizon": "#12302e", "mountain": "#081618", "cloud": "#10202a", "stars": 0.7, "cover": 0.6,
				"light": "#8aaac4", "light_energy": 0.62, "ambient": "#2e5148", "ambient_energy": 1.1, "fog": "#0e2a25", "fog_begin": 8.0, "fog_end": 44.0,
				"grass_a": "#1c4030", "grass_b": "#28523a", "dirt": "#7a7258", "tint": "#b8e0d0", "fireflies": 70, "leaves": 4, "eyes": 14,
				"beds": {"night": 0.6, "insects": 0.7, "frogs": 0.4, "shimmer": 0.3}, "calls": ["tuko", "owl", "whisper", "drip"],
				"floor": ["glow_fern", "glow_fern", "fern", "root_hump"], "cliffs": 0.1}),
		"charred": _mood({"zenith": "#1c1a2c", "mid": "#5a3a3c", "horizon": "#e0824a", "mountain": "#3a2a2e", "cloud": "#6a4a44", "moon": "#ffcf9a", "stars": 0.3, "cover": 0.8,
				"light": "#ffc090", "light_energy": 1.1, "ambient": "#75605e", "ambient_energy": 1.15, "fog": "#6a4a42", "fog_begin": 15.0, "fog_end": 74.0,
				"grass_a": "#4a4038", "grass_b": "#5c4c3e", "dirt": "#3a322e", "tint": "#ffe0c8", "fireflies": 0, "leaves": 34, "eyes": 0, "dead": 0.45,
				"beds": {"wind": 0.6, "dread": 0.35, "insects": 0.15}, "calls": ["creak", "twig", "howl"],
				"trees": BURNT, "under": ["charred_stump", "ash_tuft", "fire_lily", "charred_stump"], "floor": ["ash_tuft", "fire_lily", "ash_tuft", "charred_stump"],
				"cliffs": 0.3, "far": "charred_far"}),
		"root_maze": _mood({"zenith": "#071428", "mid": "#12405a", "horizon": "#3a8a86", "mountain": "#103040", "cloud": "#2a5a66", "moon_yaw": 20.0, "moon_up": 30.0, "moon_size": 0.12, "stars": 1.4,
				"cover": 0.3, "light": "#bfe4ff", "light_energy": 1.25, "light_yaw": 20.0, "light_up": 48.0, "ambient": "#3a7080", "ambient_energy": 1.2, "fog": "#1c5058",
				"fog_begin": 34.0, "fog_end": 170.0, "grass_a": "#2c4a30", "grass_b": "#42602f", "dirt": "#7a684e", "tint": "#d0f0ec", "fireflies": 34, "leaves": 8, "eyes": 6,
				"beds": {"night": 0.5, "canopy": 0.5, "wind": 0.3, "shimmer": 0.2}, "calls": ["owl", "creak", "nightbird", "whisper"], "cliffs": 0.05,
				"trees": ["strangler", "root_hump", "anahaw", "root_hump"], "far": "anahaw"}),
		"sanctuary": _mood({"zenith": "#0e1614", "mid": "#22301f", "horizon": "#6a6a34", "mountain": "#1a2618", "cloud": "#2c3824", "stars": 0.1, "cover": 0.85,
				"light": "#ffdf9c", "light_energy": 1.05, "light_up": 60.0, "ambient": "#66704e", "ambient_energy": 1.2, "fog": "#2e3a1e", "fog_begin": 10.0, "fog_end": 50.0,
				"grass_a": "#4c4e38", "grass_b": "#5e6044", "dirt": "#96835c", "tint": "#fff0d0", "fireflies": 40, "motes": "#ffd86a", "leaves": 0, "eyes": 0,
				"beds": {"cave": 0.5, "shimmer": 0.3, "dread": 0.2, "canopy": 0.2}, "calls": ["creak", "drip", "whisper"],
				"trees": ["strangler", "giant_a", "strangler", "strangler"], "floor": ["glow_fern", "root_hump", "root_hump", "fern"], "cliffs": 0.45}),
		"heartwood": _mood({"zenith": "#1a1230", "mid": "#4a2c4c", "horizon": "#f08a4a", "mountain": "#2c2034", "cloud": "#6a4450", "moon": "#ffdca0", "moon_yaw": 0.0, "moon_up": 24.0,
				"moon_size": 0.16, "stars": 0.8, "cover": 0.45, "light": "#ffdcb0", "light_energy": 1.45, "light_yaw": 200.0, "light_up": 68.0, "ambient": "#94829c", "ambient_energy": 1.35,
				"fog": "#5a3c4c", "fog_begin": 20.0, "fog_end": 84.0, "grass_a": "#4a5a3c", "grass_b": "#64704a", "dirt": "#7c6650", "tint": "#ffeed8", "fireflies": 24, "leaves": 26,
				"beds": {"wind": 0.5, "dread": 0.55, "canopy": 0.4, "night": 0.2}, "calls": ["howl", "creak", "owl"], "cliffs": 0.0}),
	}


## The last green-gold light under the great trees; every other mood changes some of it.
static func _mood(over: Dictionary) -> Dictionary:
	var m := {
		"zenith": "#12284a", "mid": "#3a6a6c", "horizon": "#e8c070", "mountain": "#24484a", "cloud": "#8a8a6a",
		"moon": "#fdf0cc", "moon_yaw": 330.0, "moon_up": 20.0, "moon_size": 0.09, "stars": 0.5, "cover": 0.45, "volcano_yaw": 150.0,
		"light": "#ffe0a0", "light_energy": 1.2, "light_yaw": 235.0, "light_up": 38.0, "ambient": "#5e8674", "ambient_energy": 1.3,
		"fog": "#3c6a56", "fog_begin": 18.0, "fog_end": 82.0, "grass_a": "#2c5a3a", "grass_b": "#477a44", "dirt": "#6e5a42",
		"tint": "#f4f6d8", "deep": "#123a3a", "shallow": "#2c6a5c", "foam": "#c8ecd0",
		"fireflies": 26, "leaves": 14, "eyes": 4, "dead": 0.05,
		"beds": {"canopy": 0.6, "insects": 0.4, "wind": 0.25}, "calls": ["nightbird", "tuko", "creak", "flutter"],
		"trees": WOOD, "under": UNDER, "floor": FLOOR, "cliffs": 0.12, "far": "giant_far",
	}
	m.merge(over, true)
	return m


func object_types() -> PackedStringArray:
	return ["fire_vent", "root_bridge", "smoke", "thorn_wall", "firefly_lamp", "sigil_root", "lost_folk"]


func decor_types() -> PackedStringArray:
	return ["watchtree", "tree_gate", "root_totem", "fallen_giant", "charcoal_mound", "offering_stump", "root_arbor"]


func solid_decor() -> PackedStringArray:
	return ["watchtree", "root_totem", "fallen_giant", "charcoal_mound"]


func source_types() -> PackedStringArray:
	return ["fire_vent", "firefly_lamp", "thorn_wall"]


func sink_types() -> PackedStringArray:
	return ["root_bridge"]


func item_routes() -> Dictionary:
	return {"sigil_root": "root_sigil"}


func boss_kinds() -> PackedStringArray:
	return ["kapre"]


func make_object(l: LevelLayout, m: Dictionary, pos: Vector3, _fh: int) -> Node3D:
	match str(m.type):
		"fire_vent":
			var v := FireVent.new()
			v.setup(l, m, pos)
			return v
		"root_bridge":
			var b := RootBridge.new()
			b.setup(l, m, pos)
			return b
		"smoke":
			var s := SmokeBank.new()
			s.setup(l, m)
			return s
		"thorn_wall":
			var w := ThornWall.new()
			w.setup(l, m, pos)
			return w
		"firefly_lamp":
			var f := FireflyLamp.new()
			f.setup(l, m, pos)
			return f
		"sigil_root":
			var r := SigilRoot.new()
			r.setup(l, m)
			return r
		"lost_folk":
			var p := LostFolk.new()
			p.setup(l, m)
			return p
	return null


func make_decor(_l: LevelLayout, m: Dictionary, span: float) -> Node3D:
	var out := Landmarks.build(m, span, Color.WHITE)
	match str(m.type):
		"watchtree":
			out.add_child(Landmarks._light(Vector3(0, 6.0, 0), Color("#ffc070"), 16.0, 1.8))
		"tree_gate":
			out.add_child(Landmarks._light(Vector3(0, 3.4, 1.6), Color("#ffcf7a"), 8.0, 1.2))
		"charcoal_mound":
			out.add_child(Landmarks._light(Vector3(0, 1.4, 1.2), Color("#ff8a3a"), 6.0, 1.2))
	return out


func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return WoodLook.draw_landmark(pen, rng, kind)


func draw_plant(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return WoodLook.draw(pen, rng, kind)


func big_plants() -> PackedStringArray:
	return ["giant_a", "giant_b", "giant_far", "strangler", "charred", "charred_far"]


func plant_glow() -> Dictionary:
	return {"glow_fern": 0.55, "charred": 0.3, "charred_stump": 0.35, "fire_lily": 0.15}


func make_enemy(brain: String) -> Enemy:
	match brain:
		"mask":
			return BarkMask.new()
		"crawler":
			return ThornCrawler.new()
		"ember":
			return EmberSprite.new()
		"guardian":
			return RootGuardian.new()
		"boss_kapre":
			return Kapre.new()
	return null


func make_look(_kind: String, def: Dictionary) -> EnemyLook:
	match str(def.get("brain", "")):
		"mask":
			return MaskLook.new()
		"crawler":
			return CrawlerLook.new()
		"ember":
			return EmberLook.new()
		"guardian":
			return GuardianLook.new()
		"boss_kapre":
			return KapreLook.new()
	return null


func voices() -> Dictionary:
	return {"bark_mask": ["voice_mask", 1.0], "thorn_crawler": ["voice_crawler", 1.0], "ember_sprite": ["voice_ember", 1.0],
			"root_guardian": ["voice_guardian", 1.0], "kapre": ["kapre_voice", 1.0]}


func sounds() -> Dictionary:
	return {"fire_whoosh": 3, "fire_hiss": 3, "root_grow": 3, "firefly": 2, "kapre_voice": 2, "kapre_puff": 1, "cough": 2,
			"voice_mask": 2, "voice_crawler": 2, "voice_ember": 2, "voice_guardian": 2}


func tells() -> PackedStringArray:
	return ["wind_stomp", "wind_branch", "wind_smoke", "wind_sweep", "roar", "call"]


func busy_states() -> PackedStringArray:
	return ["wind_stomp", "stomp", "wind_branch", "branch", "wind_smoke", "smoke", "wind_sweep", "sweep", "roar", "call"]


func speaker_tags() -> Dictionary:
	return {"kapre": "red"}


func clear_grants() -> Dictionary:
	return {"4-4": "root_heart"}


func playtime() -> Dictionary:
	return {"4-1": [9, 14], "4-2": [9, 14], "4-3": [10, 17], "4-4": [10, 17], "4-D": [8, 15], "4-B": [3, 6]}


## The far stone of a sigil root leads back (item_routes gives the way there).
func hops(l: LevelLayout, _active: Dictionary, opts: Dictionary) -> Array:
	var out := []
	if (opts.get("items", {}) as Dictionary).has("root_sigil"):
		for m in l.markers_of("sigil_root"):
			out.append([LayoutValidator.to_cell(m), LayoutValidator.cell_of(m)])
	return out


## A root bridge is floor once its sources are on; a thorn wall blocks until someone cuts it.
func overrides(l: LevelLayout, _puzzle: Dictionary, active: Dictionary, _opts: Dictionary) -> Dictionary:
	var out := {}
	for m in l.markers_of("root_bridge"):
		if active.has(str(m.get("id", ""))):
			for c in LayoutValidator.marker_cells(m):
				out[c] = {"piece": "floor", "h": int(m.get("h", 0)), "dir": ""}
	for m in l.markers_of("thorn_wall"):
		if not active.has(str(m.get("id", ""))):
			for c in cells_of(m):
				out[c] = {}
	return out


static func cells_of(m: Dictionary) -> Array:
	var cells: Array = LayoutValidator.marker_cells(m)
	return cells if not cells.is_empty() else [LayoutValidator.cell_of(m)]


## Vents, lamps and thorns give way to anyone who can stand beside them.
func activate(l: LevelLayout, _puzzle: Dictionary, reached: Dictionary, active: Dictionary) -> bool:
	var changed := false
	for t in ["fire_vent", "firefly_lamp", "thorn_wall"]:
		for m in l.markers_of(t):
			var id := str(m.get("id", ""))
			if not active.has(id) and cells_of(m).any(func(c: Vector2i) -> bool: return reached.has(c) or PuzzleSolver._adjacent(reached, c)):
				active[id] = true
				changed = true
	return changed


func check(l: LevelLayout, _out: PackedStringArray) -> PackedStringArray:
	var bad := PackedStringArray()
	for m in l.markers_of("root_bridge"):
		var id := str(m.get("id", ""))
		if LayoutValidator.marker_cells(m).is_empty():
			bad.append("root bridge '%s' needs `cells`" % id)
		for c in LayoutValidator.marker_cells(m):
			if l.is_walkable(c.x, c.y):
				bad.append("root bridge '%s' covers [%d, %d], which is already floor" % [id, c.x, c.y])
		if not l.links.any(func(p: Variant) -> bool: return str((p as Array)[1]) == id):
			bad.append("root bridge '%s' has nothing to grow it" % id)
	for t in ["thorn_wall", "fire_vent", "smoke"]:
		for m in l.markers_of(t):
			for c: Vector2i in cells_of(m):
				if not l.is_walkable(c.x, c.y):
					bad.append("%s '%s' covers [%d, %d], which is not floor" % [t, str(m.get("id", "")), c.x, c.y])
	for m in l.markers_of("fire_vent"):
		if float(m.get("off", 2.6)) < 1.5:
			bad.append("fire vent '%s' gives no time to cross" % str(m.get("id", "")))
	return bad


func on_level_ready(level: Level) -> void:
	if level.layout == null or not level.layout.id.begins_with("4-"):
		return
	for n in level.get_tree().get_nodes_in_group("enemies"):
		if n is Enemy and not (n is Kapre) and (n as Enemy).look() != null:
			thin_out((n as Enemy).look())


static func thin_out(look: Node3D) -> void:
	for m: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		var box := m.get_aabb().size * m.global_transform.basis.get_scale()  # as big as it is drawn
		m.visibility_range_end = FAR_FOE if box[box.max_axis_index()] > 0.34 else NEAR_BITS


## The Kapre's sweep on the ground.
func warm_effects() -> Array[Node3D]:
	return [WorldPack.glass_speck(true)]
