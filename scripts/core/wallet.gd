class_name Wallet
extends RefCounted
## Gold plus the materials. Amounts never go below 0; pay() is all or nothing.

const MATERIALS: PackedStringArray = ["wood", "metal_scraps", "spirit_dust", "crystal_shards", "sacred_sap", "echo_fragments"]
## The world a material is first found in (the others are in World 1).
const FIRST_WORLD := {"crystal_shards": 2, "sacred_sap": 4, "echo_fragments": 5}

var gold := 0
var mats := {}


func _init() -> void:
	for m in MATERIALS:
		mats[m] = 0


## "gold" or one of MATERIALS.
static func is_kind(kind: String) -> bool:
	return kind == "gold" or MATERIALS.has(kind)


## Whether the menus show this material yet: its world is open, or some was found.
func known(kind: String, open_world: int) -> bool:
	return open_world >= int(FIRST_WORLD.get(kind, 1)) or amount(kind) > 0


func amount(kind: String) -> int:
	if kind == "gold":
		return gold
	return int(mats.get(kind, 0))


## Adds `n` (negative takes away, clamped at 0). Unknown kinds warn and are ignored.
func add(kind: String, n: int) -> void:
	if kind == "gold":
		gold = maxi(0, gold + n)
	elif MATERIALS.has(kind):
		mats[kind] = maxi(0, int(mats.get(kind, 0)) + n)
	else:
		push_warning("Wallet: unknown kind '%s' ignored" % kind)


## `cost` maps kinds to amounts; entries of 0 or less are free. An unknown kind can't be paid.
func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		var n := int(cost[k])
		if n <= 0:
			continue
		if not is_kind(str(k)) or amount(str(k)) < n:
			return false
	return true


## Takes the whole cost, or nothing at all when anything is short.
func pay(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for k in cost:
		var n := int(cost[k])
		if n > 0:
			add(str(k), -n)
	return true


func to_dict() -> Dictionary:
	return {"gold": gold, "mats": mats.duplicate()}


static func from_dict(d: Dictionary) -> Wallet:
	var w := Wallet.new()
	w.gold = maxi(0, int(d.get("gold", 0)))
	var m: Variant = d.get("mats", {})
	if m is Dictionary:
		for k in MATERIALS:
			w.mats[k] = maxi(0, int((m as Dictionary).get(k, 0)))
	return w
