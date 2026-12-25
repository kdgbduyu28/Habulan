class_name WorldPacks
extends RefCounted
## The worlds built as packs (3 to 6) and merged views of what they add.

const SCRIPTS: Array = [
	"res://scripts/worlds/world3.gd", "res://scripts/worlds/world4.gd",
	"res://scripts/worlds/world5.gd", "res://scripts/worlds/world6.gd",
]

static var _all: Array[WorldPack] = []
static var _lists: Dictionary = {}
static var _dicts: Dictionary = {}


static func all() -> Array[WorldPack]:
	if _all.is_empty():
		var made: Array[WorldPack] = []
		for path: String in SCRIPTS:
			made.append((load(path) as GDScript).new() as WorldPack)
		_all = made
	return _all


## The pack a level such as "6-B" belongs to, or null (Worlds 1 and 2, dev rooms).
static func of_level(id: String) -> WorldPack:
	var i := id.get_slice("-", 0).to_int() - 3
	return all()[i] if i >= 0 and i < all().size() else null


## Every pack's `method` list joined onto `base` (cached per method).
static func list(method: String, base := PackedStringArray()) -> PackedStringArray:
	var key := method if base.is_empty() else method + "+"
	if not _lists.has(key):
		var out := base.duplicate()
		for p in all():
			out.append_array(p.call(method))
		_lists[key] = out
	return _lists[key]


## Every pack's `method` dictionary merged over `base` (cached per method).
static func dict(method: String, base := {}) -> Dictionary:
	# Kept apart: with and without a base are two different tables.
	var key := method if base.is_empty() else method + "+base"
	if not _dicts.has(key):
		var out := base.duplicate()
		for p in all():
			out.merge(p.call(method) as Dictionary, true)
		_dicts[key] = out
	return _dicts[key]


static func make_object(l: LevelLayout, m: Dictionary, pos: Vector3, fh: int) -> Node3D:
	for p in all():
		if p.object_types().has(str(m.get("type", ""))):
			return p.make_object(l, m, pos, fh)
	return null


static func make_decor(l: LevelLayout, m: Dictionary, span: float) -> Node3D:
	for p in all():
		if p.decor_types().has(str(m.get("type", ""))):
			return p.make_decor(l, m, span)
	return null


static func make_enemy(brain: String) -> Enemy:
	for p in all():
		var e := p.make_enemy(brain)
		if e != null:
			return e
	return null


static func make_look(kind: String, def: Dictionary) -> EnemyLook:
	for p in all():
		var k := p.make_look(kind, def)
		if k != null:
			return k
	return null


static func draw_landmark(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	for p in all():
		if p.draw_landmark(pen, rng, kind):
			return true
	return false


static func draw_plant(pen: MeshPen, rng: RandomNumberGenerator, kind: String) -> bool:
	for p in all():
		if p.draw_plant(pen, rng, kind):
			return true
	return false


## Object types that only a world reward opens, for the validator and the solver.
static func item_routes() -> Dictionary:
	return dict("item_routes")


## Every world reward held: the solver's `items` option for "can this secret be reached at all".
static func every_item() -> Dictionary:
	var out := {}
	for t in item_routes():
		out[str(item_routes()[t])] = true
	return out
