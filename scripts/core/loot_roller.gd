class_name LootRoller
extends RefCounted
## Rolls gear. Chest loot is for the hero who opened it; shop gear is made with make_item.

## Common, Rare, Epic, Legendary weights of a reward-room chest (never a Common).
const CHEST_WEIGHTS := [0, 50, 40, 10]
const AFFIX_COUNT := [0, 1, 2, 3]

var rng: RandomNumberGenerator


func _init(p_rng: RandomNumberGenerator = null) -> void:
	rng = p_rng if p_rng != null else RandomNumberGenerator.new()
	if p_rng == null:
		rng.randomize()


func roll_rarity(weights: Array = CHEST_WEIGHTS) -> int:
	var total := 0
	for w in weights:
		total += int(w)
	var r := rng.randi_range(1, total)
	for i in weights.size():
		r -= int(weights[i])
		if r <= 0:
			return i
	return weights.size() - 1


## One item of a given base, rarity (0-3) and level, with AFFIX_COUNT[rarity] affixes.
func make_item(base_id: String, rarity: int, item_level: int, uid: String = "") -> Item:
	var item := Item.new()
	item.uid = uid if uid != "" else _new_uid()
	item.base_id = base_id
	item.rarity = clampi(rarity, 0, 3)
	item.item_level = maxi(1, item_level)
	item.affixes = _roll_affixes(AFFIX_COUNT[item.rarity], item.item_level)
	return item


## The reward-room chest: gear the hero can wear, at the stage's item level.
func roll_chest(stage: Dictionary, hero_id: String) -> Item:
	var pool: Array = []
	var bases := Db.item_bases()
	for id in bases:
		if hero_id in bases[id].get("heroes", []):
			pool.append(id)
	if pool.is_empty():
		return null
	pool.sort()
	var base_id: String = pool[rng.randi_range(0, pool.size() - 1)]
	return make_item(base_id, roll_rarity(), int(stage.get("item_level", 1)))


func _roll_affixes(count: int, item_level: int) -> Array:
	var defs := Db.affixes()
	var ids: Array = defs.keys()
	ids.sort()
	var out: Array = []
	for n in mini(count, ids.size()):
		var id: String = ids.pop_at(rng.randi_range(0, ids.size() - 1))
		var d: Dictionary = defs[id]
		var v: float = lerpf(float(d.min), float(d.max), rng.randf()) + float(d.per_level) * item_level
		out.append({"id": id, "value": snappedf(v, 0.001)})
	return out


func _new_uid() -> String:
	return "%d-%d" % [int(Time.get_unix_time_from_system() * 1000.0), rng.randi()]
