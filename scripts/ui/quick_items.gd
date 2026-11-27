class_name QuickItems
extends RefCounted
## Quick-slot use inside a level (quick_1 / quick_2, or a touch tap). The item comes off the
## save at once (Consumables.use), so a used one stays used even after a death, a quit or a
## resume. Effects (data/consumables.json `effect`): heal_q heals, stamina_full refills stamina
## and boosts its regen (regen_mult for regen_time s), ward_hits arms the ward salt for
## ward_time s. An empty slot, or an item that would do nothing (a rice cake at full hearts),
## is not used.


## The item id in `hero`'s quick slot `slot`, or "".
static func slot_item(save: SaveGame, hero: String, slot: int) -> String:
	if save == null or slot < 0 or slot >= Upgrades.quick_slots(save):
		return ""
	var list: Variant = save.quick.get(hero, [])
	if list is Array and slot < (list as Array).size():
		return str((list as Array)[slot])
	return ""


## Uses the item in quick slot `slot` on `hero`. True when one was used. `result` (the run's
## LevelResult) counts it in consumables_used.
static func use(save: SaveGame, hero: Hero, slot: int, result: LevelResult = null) -> bool:
	if hero == null:
		return false
	var id := slot_item(save, hero.hero_id, slot)
	if id == "" or Consumables.count(save, id) <= 0:
		return false
	var eff: Variant = Consumables.def(id).get("effect", {})
	if not eff is Dictionary or not apply(hero, eff):
		return false
	Consumables.use(save, id)
	if result != null:
		result.consumables_used[id] = int(result.consumables_used.get(id, 0)) + 1
	return true


## Applies one effect to the hero. False when it would change nothing.
static func apply(hero: Hero, eff: Dictionary) -> bool:
	var did := false
	var v := hero.vitals
	if eff.has("heal_q") and v.quarters < v.max_quarters:
		v.heal(int(eff.heal_q))
		did = true
	if bool(eff.get("stamina_full", false)):
		v.stamina = v.stamina_max
		v.boost_regen(float(eff.get("regen_mult", 1.0)), float(eff.get("regen_time", 0.0)))
		did = true
	if int(eff.get("ward_hits", 0)) > 0:
		hero.arm_ward(int(eff.ward_hits), float(eff.get("ward_time", 30.0)))
		did = true
	return did
