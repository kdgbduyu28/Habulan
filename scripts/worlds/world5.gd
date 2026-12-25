extends WorldPack
## World 5, the Forgotten Village: water and echoes
## (docs/superpowers/specs/2026-12-24-habulan-worlds-3-6-design.md).

const TREES := ["drowned_tree", "mangrove", "nipa", "broken_wall"]
const UNDER := ["cattail", "nipa", "fern", "tiles"]
const FLOOR := ["grass", "cattail", "grass", "tiles", "pebbles"]
const LAMP := Color("#ffcf7a")


func themes() -> Dictionary:
	return {"village": {"base": "forest", "mood": "blue_hour"}, "sunken": {"base": "shrine", "mood": "sunken_shrine"}}


func moods() -> Dictionary:
	return {
		"blue_hour": _mood({}),
		"bell_square": _mood({"zenith": "#2a2f66", "mid": "#6a68a4", "horizon": "#ffb08a", "fog": "#7f7ea8", "light": "#ffdcc0", "ambient": "#7474ac", "tint": "#f2ecff",
				"grass_a": "#4c6a62", "grass_b": "#6a8468", "beds": {"wind": 0.3, "night": 0.4, "river": 0.25}, "calls": ["chime", "nightbird", "whisper", "creak"],
				"trees": ["broken_wall", "drowned_tree", "broken_wall", "nipa"], "cliffs": 0.15}),
		"old_homes": _mood({"zenith": "#1f3a5c", "mid": "#4a7c94", "horizon": "#a8d8cc", "fog": "#5f8c98", "fog_begin": 15.0, "fog_end": 72.0, "ambient": "#62869c", "tint": "#e6fbff",
				"grass_a": "#3f6a5c", "grass_b": "#5c8a6c", "fireflies": 26, "beds": {"night": 0.4, "frogs": 0.35, "canopy": 0.25}, "calls": ["creak", "whisper", "drip", "tuko"],
				"trees": ["broken_wall", "mangrove", "broken_wall", "nipa"], "cliffs": 0.06}),
		"ghost_lake": _mood({"zenith": "#141d44", "mid": "#38507e", "horizon": "#9ab8d8", "moon_size": 0.2, "moon_up": 20.0, "stars": 0.9, "cover": 0.3, "fog": "#4c6690", "fog_begin": 16.0,
				"fog_end": 84.0, "light": "#d0e0ff", "light_energy": 1.15, "ambient": "#5c74a8", "tint": "#e4ecff", "grass_a": "#3c5a5c", "grass_b": "#587a72", "fireflies": 30, "motes": "#a8f4ff",
				"beds": {"night": 0.35, "river": 0.4, "wind": 0.25, "dread": 0.15}, "calls": ["owl", "whisper", "nightbird", "creak"], "trees": ["drowned_tree", "drowned_tree", "nipa", "mangrove"],
				"floor": ["grass", "pebbles", "grass", "ghost_lotus", "cattail"]}),
		"sunken_shrine": _mood({"zenith": "#12303c", "mid": "#2c5c68", "horizon": "#7fc8c0", "fog": "#2f5f6c", "fog_begin": 14.0, "fog_end": 58.0, "light": "#d4fff4", "light_energy": 1.0,
				"ambient": "#5a8c98", "tint": "#dcfffa", "dirt": "#6f8a8c", "grass_a": "#3c6660", "grass_b": "#4f7c70", "leaves": 0, "fireflies": 18, "motes": "#a8fff0",
				"beds": {"cave": 0.45, "river": 0.35, "shimmer": 0.25}, "calls": ["drip", "drip", "chime", "whisper"]}),
		"moon_isle": _mood({"zenith": "#0f1538", "mid": "#33477a", "horizon": "#b8c8ec", "moon_size": 0.3, "moon_up": 24.0, "stars": 1.0, "cover": 0.15, "fog": "#40588c", "fog_begin": 20.0,
				"fog_end": 92.0, "light": "#dce8ff", "light_energy": 1.2, "ambient": "#5a70a8", "tint": "#e2eaff", "grass_a": "#3c5660", "grass_b": "#50707a", "dirt": "#7c8898",
				"deep": "#142c50", "shallow": "#3c6c98", "fireflies": 34, "motes": "#d8ecff", "beds": {"river": 0.5, "wind": 0.35, "shimmer": 0.3}, "calls": ["whisper", "chime"],
				"trees": ["drowned_tree", "nipa"], "floor": ["grass", "pebbles", "grass", "ghost_lotus"], "cliffs": 0.0, "far": "none"}),
	}


## Blue hour over still water, with `over` changed.
static func _mood(over: Dictionary) -> Dictionary:
	var m := {
		"zenith": "#22386e", "mid": "#5a80ac", "horizon": "#ffc8a0", "mountain": "#48608a",
		"cloud": "#a8a8cc", "moon": "#f0f4ff", "moon_yaw": 200.0, "moon_up": 18.0, "moon_size": 0.13,
		"stars": 0.45, "cover": 0.45, "volcano_yaw": 60.0,
		"light": "#e8e8ff", "light_energy": 1.2, "light_yaw": 205.0, "light_up": 40.0,
		"ambient": "#6c86b4", "ambient_energy": 1.25, "fog": "#7088ac", "fog_begin": 18.0, "fog_end": 88.0,
		"grass_a": "#456a5e", "grass_b": "#638670", "dirt": "#8a8a90", "tint": "#e8f0ff",
		"deep": "#17405c", "shallow": "#4a8ca4", "foam": "#dcf6ff",
		"fireflies": 16, "leaves": 4, "eyes": 0, "dead": 0.05,
		"beds": {"night": 0.35, "river": 0.45, "frogs": 0.3}, "calls": ["nightbird", "drip", "whisper", "creak"],
		"trees": TREES, "under": UNDER, "floor": FLOOR, "cliffs": 0.12, "far": "nipa_far",
	}
	m.merge(over, true)
	return m


func object_types() -> PackedStringArray:
	return ["sluice", "flood", "echo_bell", "mirror", "ferry", "echo_door", "memory", "sink_stone"]


func decor_types() -> PackedStringArray:
	return ["tile_house", "dark_house", "sunken_roof", "chapel", "bell_tower", "tomb", "pew", "table", "column", "capiz_lamp", "fishpot", "home"]


func solid_decor() -> PackedStringArray:
	return ["tile_house", "dark_house", "chapel", "bell_tower", "tomb", "pew", "table", "column"]


func walkable_types() -> PackedStringArray:
	return ["sluice", "echo_bell", "mirror", "ferry", "echo_door", "memory"]


func source_types() -> PackedStringArray:
	return ["sluice", "echo_bell"]


func sink_types() -> PackedStringArray:
	return ["flood", "mirror", "ferry"]


func item_routes() -> Dictionary:
	return {"echo_door": EchoDoor.ITEM}


func boss_kinds() -> PackedStringArray:
	return ["multo"]


func make_object(l: LevelLayout, m: Dictionary, pos: Vector3, _fh: int) -> Node3D:
	match str(m.type):
		"sluice":
			var s := Sluice.new()
			s.setup(m)
			return s
		"flood":
			var f := Flood.new()
			f.setup(l, m, pos)
			return f
		"echo_bell":
			var b := EchoBellPost.new()
			b.setup(m)
			return b
		"mirror":
			var g := MirrorGate.new()
			g.setup(l, m)
			return g
		"ferry":
			var y := Ferry.new()
			y.setup(l, m, pos)
			return y
		"echo_door":
			var d := EchoDoor.new()
			d.setup(l, m)
			return d
		"memory":
			var e := MemoryLight.new()
			e.setup(m)
			return e
		"sink_stone":
			var k := SinkStone.new()
			k.setup(l, m, pos)
			return k
	return null


func make_decor(l: LevelLayout, m: Dictionary, span: float) -> Node3D:
	var type := str(m.type)
	if type == "home":
		var h := HomeShell.new()
		h.setup(l, m)
		return h
	if not type in decor_types():
		return null
	var n := Landmarks.build(m, span, Color.WHITE)
	match type:
		"tile_house":
			n.add_child(Landmarks._light(Vector3(0, 2.4, 2.4) * span / 4.0, LAMP, 7.0, 1.0))
		"capiz_lamp":
			n.add_child(Landmarks._light(Vector3(0.55, 2.1, 0), LAMP, 7.0, 1.3))
		"sunken_roof":
			(n.get_node("Model") as Node3D).scale = Vector3.ONE * span / 4.0
	return _on_ground(l, m, n, span) if type in solid_decor() else n


## The village stands a metre up and wall cells don't, so solid pieces get a footing as high as the
## ground beside them.
func _on_ground(l: LevelLayout, m: Dictionary, n: Node3D, span: float) -> Node3D:
	var at := LayoutValidator.cell_of(m)
	var size := clampi(int(m.get("size", 1)), 1, 3)
	var lift := 0.0
	for ring in [1, 2, 3]:
		for y in range(at.y - ring, at.y + size + ring):
			for x in range(at.x - ring, at.x + size + ring):
				if str(l.cell_at(x, y).get("piece", "")) == "floor":
					var h := float(int(l.cell_at(x, y).get("h", 0)))
					lift = h if lift <= 0.0 else minf(lift, h)
		if lift > 0.0:
			break
	if lift <= 0.0:
		return n
	var root := Node3D.new()
	root.add_child(n)
	n.position.y = lift
	var foot := LevelBuilder.box_mesh(Vector3(span, lift + 0.5, span), Vector3(0, (lift - 0.5) * 0.5 - 0.01, 0), Color.WHITE)
	foot.material_override = Toon.material(Color("#5f7d7c") if l.base_theme() == "shrine" else Moods.color(Moods.of(l), "grass_a"), false)
	foot.rotation.y = -deg_to_rad(float(m.get("facing", 0.0)))
	root.add_child(foot)
	return root


func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return VillageLook.draw_landmark(pen, rng, kind)


func draw_plant(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	return VillageLook.draw(pen, rng, kind)


func big_plants() -> PackedStringArray:
	return ["drowned_tree", "mangrove", "broken_wall"]


func plant_glow() -> Dictionary:
	return {"ghost_lotus": 0.5}


func make_enemy(brain: String) -> Enemy:
	match brain:
		"shade":
			return MistShade.new()
		"drowned":
			return DrownedHusk.new()
		"wraith":
			return BellWraith.new()
		"mirror_double":
			return MirrorDouble.new()
		"keeper":
			return CryptKeeper.new()
		"boss_multo":
			return WhiteLady.new()
	return null


func make_look(_kind: String, def: Dictionary) -> EnemyLook:
	match str(def.get("brain", "")):
		"shade":
			return ShadeLook.new()
		"drowned":
			return DrownedLook.new()
		"wraith":
			return WraithLook.new()
		"mirror_double":
			return MirrorLook.new()
		"keeper":
			return KeeperLook.new()
		"boss_multo":
			return LadyLook.new()
	return null


func voices() -> Dictionary:
	return {"mist_shade": ["whisper", 1.2], "drowned_husk": ["voice_drowned", 1.0], "bell_wraith": ["voice_wisp", 0.7],
			"mirror_double": ["mirror", 1.3], "crypt_keeper": ["voice_drowned", 0.8], "multo": ["voice_lady", 1.0]}


func sounds() -> Dictionary:
	return {"echo_bell": 2, "bell_dull": 1, "drain": 1, "splash": 3, "mirror": 2, "spirit_burst": 2, "wave_rise": 1, "wave_break": 1,
			"voice_drowned": 2, "voice_lady": 2, "lullaby": 1}


func tells() -> PackedStringArray:
	return ["wind_sweep", "wind_wave", "lamp", "rise", "form"]


func busy_states() -> PackedStringArray:
	return ["rise", "fade", "form", "lamp", "lamp_rest", "toll", "drift", "come", "wind_sweep", "sweep", "wind_wave", "wave", "summon", "sink"]


func speaker_tags() -> Dictionary:
	return {"multo": "blue"}


func clear_grants() -> Dictionary:
	return {"5-4": "shrine_locket"}


func playtime() -> Dictionary:
	return {"5-1": [9, 14], "5-2": [9, 15], "5-3": [10, 17], "5-4": [10, 17], "5-D": [8, 15], "5-B": [3, 6]}


## Whether every link that ends at `id` starts at something active.
static func _on(l: LevelLayout, id: String, active: Dictionary) -> bool:
	for p in l.links:
		if str((p as Array)[1]) == id and not active.has(str((p as Array)[0])):
			return false
	return true


## Mirrors and ferries work both ways, and so does an echo door for whoever has the bell.
func hops(l: LevelLayout, active: Dictionary, opts: Dictionary) -> Array:
	var out: Array = []
	var all := bool(opts.get("all", false))
	for m in l.markers_of("mirror"):
		if all or _on(l, str(m.id), active):
			out.append([LayoutValidator.cell_of(m), LayoutValidator.cell_of(l.marker(str(m.get("to", ""))))])
	for m in l.markers_of("ferry"):
		if all or _on(l, str(m.id), active):
			out.append([LayoutValidator.cell_of(m), LayoutValidator.to_cell(m)])
			out.append([LayoutValidator.to_cell(m), LayoutValidator.cell_of(m)])
	var items: Variant = opts.get("items", {})
	for m in l.markers_of("echo_door"):
		if items is Dictionary and (items as Dictionary).has(EchoDoor.ITEM):
			out.append([LayoutValidator.to_cell(m), LayoutValidator.cell_of(m)])
	return out


## Drained floods and the White Lady's stones are floor.
func overrides(l: LevelLayout, _puzzle: Dictionary, active: Dictionary, _opts: Dictionary) -> Dictionary:
	var out := {}
	for m in l.markers_of("flood") + l.markers_of("sink_stone"):
		if str(m.type) == "flood" and not _on(l, str(m.id), active):
			continue
		for c in LayoutValidator.marker_cells(m):
			out[c] = {"piece": "floor", "h": int(m.get("h", 0)), "dir": ""}
	return out


## Anyone can turn a sluice they can reach. Bells count once the whole group can be reached.
func activate(l: LevelLayout, _puzzle: Dictionary, reached: Dictionary, active: Dictionary) -> bool:
	var changed := false
	for m in l.markers_of("sluice"):
		if not active.has(str(m.id)) and reached.has(LayoutValidator.cell_of(m)):
			active[str(m.id)] = true
			changed = true
	for m in l.markers_of("echo_bell"):
		if active.has(str(m.id)):
			continue
		if _bells(l, str(m.get("group", ""))).all(func(b: Dictionary) -> bool: return reached.has(LayoutValidator.cell_of(b))):
			active[str(m.id)] = true
			changed = true
	return changed


static func _bells(l: LevelLayout, group: String) -> Array:
	return l.markers_of("echo_bell").filter(func(b: Dictionary) -> bool: return str(b.get("group", "")) == group)


func check(l: LevelLayout, out: PackedStringArray) -> PackedStringArray:
	var bad := PackedStringArray()
	for m in l.markers_of("flood") + l.markers_of("sink_stone"):
		for c in LayoutValidator.marker_cells(m):
			if str(l.cell_at(c.x, c.y).get("piece", "")) != "water":
				bad.append("%s '%s' covers [%d, %d], which is not water" % [str(m.type), str(m.id), c.x, c.y])
	for m in l.markers_of("flood"):
		if not l.links.any(func(p: Variant) -> bool: return str((p as Array)[1]) == str(m.id)):
			bad.append("flood '%s' has nothing to drain it" % str(m.id))
	for m in l.markers_of("mirror"):
		var twin := l.marker(str(m.get("to", "")))
		if str(twin.get("type", "")) != "mirror" or str(twin.get("to", "")) != str(m.id):
			bad.append("mirror '%s' has no twin that leads back" % str(m.id))
		elif int(twin.get("sign", 0)) != int(m.get("sign", 0)):
			bad.append("mirror '%s' and its twin show different signs" % str(m.id))
	for m in l.markers_of("ferry") + l.markers_of("echo_door"):
		var to := LayoutValidator.to_cell(m)
		if not l.is_walkable(to.x, to.y):
			bad.append("%s '%s' has no floor to land on" % [str(m.type), str(m.id)])
	var seen := {}
	for m in l.markers_of("echo_bell"):
		var g := str(m.get("group", ""))
		if seen.has(g):
			continue
		seen[g] = true
		var orders := _bells(l, g).map(func(b: Dictionary) -> int: return int(b.get("order", 0)))
		orders.sort()
		if orders != range(1, orders.size() + 1):
			bad.append("bells '%s' are not numbered 1..%d" % [g, orders.size()])
	for m in l.markers_of("sluice") + l.markers_of("echo_bell").filter(func(b: Dictionary) -> bool: return int(b.get("order", 0)) == 1):
		if bool(m.get("secret", false)):
			continue
		var at := LayoutValidator.cell_of(m)
		if not l.markers_of("hint").any(func(h: Dictionary) -> bool:
				var d := (LayoutValidator.cell_of(h) - at).abs()
				return maxi(d.x, d.y) <= 3):
			bad.append("%s '%s' has no hint near it" % [str(m.type), str(m.id)])
	return bad


## Once the lady's name has been found and told, she is laid to rest by it.
func on_level_ready(level: Level) -> void:
	if level.layout == null or level.layout.id != "5-B":
		return
	var s := level._save()
	if s != null and bool(QuestBook.state(s, "s_true_name").get("done", false)):
		for p in level.get_tree().get_nodes_in_group("pickup"):
			if p is Pickup and (p as Pickup).after_dialogue == "after_multo":
				(p as Pickup).after_dialogue = "after_multo_named"


## Flood water: a level can start dry.
func warm_effects() -> Array[Node3D]:
	return [WorldPack.glass_speck(false)]
