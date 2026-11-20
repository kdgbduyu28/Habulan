class_name LootRoller
extends RefCounted
## Rolls gear and gold. `source` is "normal", "elite", "boss", "chest" or "ambient".

const DROP_CHANCE := {"normal": 0.12, "elite": 0.5, "boss": 1.0, "chest": 1.0, "ambient": 0.0}
const RARITY_WEIGHTS := {
	"normal": [70, 25, 5, 0],
	"elite": [30, 50, 17, 3],
	"boss": [0, 60, 30, 10],
	"chest": [0, 50, 40, 10],
	"ambient": [100, 0, 0, 0],
}
const GOLD_MULT := {"normal": 1.0, "elite": 3.0, "boss": 15.0, "chest": 10.0, "ambient": 0.5}
const AFFIX_COUNT := [0, 1, 2, 3]

var rng: RandomNumberGenerator


func _init(p_rng: RandomNumberGenerator = null) -> void:
	rng = p_rng if p_rng != null else RandomNumberGenerator.new()
	if p_rng == null:
		rng.randomize()


func roll_rarity(source: String, max_rarity: int) -> int:
	var weights: Array = RARITY_WEIGHTS.get(source, RARITY_WEIGHTS.normal)
	var total := 0
	for w in weights:
		total += w
	var r := rng.randi_range(1, total)
	var rarity := 0
	for i in weights.size():
		r -= weights[i]
		if r <= 0:
			rarity = i
			break
	rarity = mini(rarity, max_rarity)
	if source in ["boss", "chest"]:
		rarity = maxi(rarity, Item.Rarity.RARE)
	return rarity


## Returns null when nothing drops.
func roll_item(source: String, dungeon: Dictionary, class_id: String, uid: String = "") -> Item:
	if rng.randf() >= DROP_CHANCE.get(source, 0.0):
		return null
	var item := Item.new()
	item.uid = uid if uid != "" else _new_uid()
	item.base_id = _pick_base(source, class_id)
	item.rarity = roll_rarity(source, int(dungeon.get("max_rarity", 3)))
	var rec := int(dungeon.get("recommended_level", 1))
	item.item_level = clampi(rec + rng.randi_range(0, 2), 1, XpCurve.LEVEL_CAP)
	item.affixes = _roll_affixes(AFFIX_COUNT[item.rarity], item.item_level)
	if item.rarity == Item.Rarity.LEGENDARY:
		item.legendary_id = _pick_legendary(item, class_id)
	return item


func roll_gold(dungeon: Dictionary, source: String) -> int:
	var span: Array = dungeon.get("gold", [1, 3])
	var amount := rng.randi_range(int(span[0]), int(span[1]))
	return maxi(0, roundi(amount * GOLD_MULT.get(source, 1.0)))


func _pick_base(source: String, class_id: String) -> String:
	var bases := Db.item_bases()
	var pool: Array = []
	if source in ["boss", "chest"]:
		# Always useful to the hero who earned it: their class's weapon or a shared slot.
		for id in bases:
			if class_id in bases[id].classes:
				pool.append(id)
	else:
		pool = bases.keys()
	pool.sort()
	return pool[rng.randi_range(0, pool.size() - 1)]


func _roll_affixes(count: int, item_level: int) -> Array:
	var defs := Db.affixes()
	var ids: Array = defs.keys()
	ids.sort()
	var out: Array = []
	for n in count:
		var id: String = ids.pop_at(rng.randi_range(0, ids.size() - 1))
		var d: Dictionary = defs[id]
		var v: float = lerpf(float(d.min), float(d.max), rng.randf()) + float(d.per_level) * item_level
		out.append({"id": id, "value": snappedf(v, 0.001)})
	return out


func _pick_legendary(item: Item, class_id: String) -> String:
	var owner_class := class_id
	if item.slot() == "weapon" and not item.allowed_classes().is_empty():
		owner_class = item.allowed_classes()[0]
	var pool: Array = []
	var legs := Db.legendaries()
	for id in legs:
		if legs[id]["class"] == owner_class:
			pool.append(id)
	pool.sort()
	return pool[rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else ""


func _new_uid() -> String:
	return "%d-%d" % [int(Time.get_unix_time_from_system() * 1000.0), rng.randi()]
