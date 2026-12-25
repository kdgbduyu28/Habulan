class_name WorldPack
extends RefCounted
## Everything one world adds to the game, behind one interface (docs/adding-a-world.md). A world
## overrides what it needs; every method here is a harmless default. Its data tables live in
## data/w<N>/*.json (Db merges them).


## Theme name -> {"base": "forest" | "shrine" | "burrow", "mood": default mood}. The base decides
## how the ground, walls and sky are built; the mood's colours and plants make it another place.
func themes() -> Dictionary:
	return {}


## Mood name -> the same keys as Moods.MOODS. Extra keys: "trees", "under", "floor" (plant kinds),
## "cliffs" (0..1, how many walls beside the path are bare rock), "far" (the plant that fills the
## distance instead of round jungle crowns; a cheap one, or "none" for bare ground and open sky).
func moods() -> Dictionary:
	return {}


## Marker types built by make_object.
func object_types() -> PackedStringArray:
	return PackedStringArray()


## Marker types built by make_decor or draw_landmark (visual only).
func decor_types() -> PackedStringArray:
	return PackedStringArray()


## The decor types too big to walk through: they stand on wall cells.
func solid_decor() -> PackedStringArray:
	return PackedStringArray()


## Object types whose `at` must be walkable.
func walkable_types() -> PackedStringArray:
	return PackedStringArray()


## Object types that may start a link (they have is_active()).
func source_types() -> PackedStringArray:
	return PackedStringArray()


## Object types a link may end at besides gates and lifts (they have add_source(node)).
func sink_types() -> PackedStringArray:
	return PackedStringArray()


## Object type -> the world reward (SaveGame.upgrades id) that opens it as a way from `at` to `to`.
func item_routes() -> Dictionary:
	return {}


func boss_kinds() -> PackedStringArray:
	return PackedStringArray()


func make_object(_l: LevelLayout, _m: Dictionary, _pos: Vector3, _fh: int) -> Node3D:
	return null


## A decor node for marker `m`, or null to use draw_landmark.
func make_decor(_l: LevelLayout, _m: Dictionary, _span: float) -> Node3D:
	return null


## Draws landmark `kind` (4 m across at scale 1) into `pen`; false when it isn't this world's.
func draw_landmark(_pen: MeshPen, _rng: RandomNumberGenerator, _kind: String) -> bool:
	return false


## Draws plant `kind` into `pen`; false when it isn't this world's.
func draw_plant(_pen: MeshPen, _rng: RandomNumberGenerator, _kind: String) -> bool:
	return false


## Plants that cast shadows and are never range-culled.
func big_plants() -> PackedStringArray:
	return PackedStringArray()


## Plant kind -> how much it shines on its own (0..1).
func plant_glow() -> Dictionary:
	return {}


## The enemy class for a `brain`, or null when it isn't this world's.
func make_enemy(_brain: String) -> Enemy:
	return null


## The code-built body for an enemy kind, or null.
func make_look(_kind: String, _def: Dictionary) -> EnemyLook:
	return null


## One of each effect with a shader of its own that first shows in the middle of a fight. The level
## draws them tiny at the start, so the game doesn't hitch when the real one appears.
func warm_effects() -> Array[Node3D]:
	return []


## A speck of the see-through plain material seen from both sides, for warm_effects():
## `tinted` when the mesh brings its own colours.
static func glass_speck(tinted: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = tinted
	m.albedo_color = Color(1, 1, 1, 0.3)
	mi.material_override = m
	return mi


## Enemy kind -> [sound, pitch], like Enemy.VOICES.
func voices() -> Dictionary:
	return {}


## Sound name -> how many takes assets/audio/sfx/<name>_<n>.wav has.
func sounds() -> Dictionary:
	return {}


## Boss states that count as a wind-up for the off-screen arrows.
func tells() -> PackedStringArray:
	return PackedStringArray()


## Enemy states that refuse a talk nearby.
func busy_states() -> PackedStringArray:
	return PackedStringArray()


## Level id -> the key item clearing it always grants (so a skipped pickup can't lock a dungeon).
func clear_grants() -> Dictionary:
	return {}


## Level id -> [shortest, longest] first visit in minutes (Playtime).
func playtime() -> Dictionary:
	return {}


## Speaker portrait -> brush colour in conversations.
func speaker_tags() -> Dictionary:
	return {}


## Solver: more moves, [[from: Vector2i, to: Vector2i], ...], given what is active.
func hops(_l: LevelLayout, _active: Dictionary, _opts: Dictionary) -> Array:
	return []


## Solver: cells that differ from the grid now ({Vector2i: cell}); {} blocks a cell.
func overrides(_l: LevelLayout, _puzzle: Dictionary, _active: Dictionary, _opts: Dictionary) -> Dictionary:
	return {}


## Solver: turns on what this hero can turn on from `reached`; true when anything changed.
func activate(_l: LevelLayout, _puzzle: Dictionary, _reached: Dictionary, _active: Dictionary) -> bool:
	return false


## Validator: this world's own rules; problems go to `out`.
func check(_l: LevelLayout, _out: PackedStringArray) -> PackedStringArray:
	return PackedStringArray()


## Called once a level is built and wired (extra nodes, music, scripted moments).
func on_level_ready(_level: Level) -> void:
	pass
