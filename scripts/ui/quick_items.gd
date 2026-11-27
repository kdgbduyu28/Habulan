class_name QuickItems
extends RefCounted
## Quick-slot use inside a level (quick_1 / quick_2, or a touch tap). The item comes off the
## save at once (Consumables.use), so a used one stays used even after a death, a quit or a
## resume. Effects (data/consumables.json `effect`): heal_q heals, stamina_full refills stamina
## and boosts its regen (regen_mult for regen_time s), ward_hits arms the ward salt for
## ward_time s. An empty slot, or an item that would do nothing (a rice cake at full hearts),
## is not used.
##
## The Spirit Lantern (Plan 4) is a key item in save.upgrades, not a consumable: once owned it
## is a fixed extra quick entry (quick_3) that never uses a consumable slot. Using it reveals
## every "hidden" node within LANTERN_RADIUS for LANTERN_TIME, then cools down for
## LANTERN_COOLDOWN (Level keeps the timer). Every hero can use it.

const LANTERN_ID := "spirit_lantern"
const LANTERN_RADIUS := 6.0
const LANTERN_TIME := 8.0
const LANTERN_COOLDOWN := 12.0


static func owns_lantern(save: SaveGame) -> bool:
	return save != null and save.upgrades.has(LANTERN_ID)


## Reveals the "hidden" nodes (slabs, chests, extras, waterfalls) within LANTERN_RADIUS of `at`
## for LANTERN_TIME. Returns how many it reached.
static func lantern_reveal(tree: SceneTree, at: Vector3, layout: LevelLayout) -> int:
	var n := 0
	if tree == null:
		return n
	for node in tree.get_nodes_in_group("hidden"):
		if node is Node3D and node.has_method("reveal") and within(node as Node3D, at, LANTERN_RADIUS, layout):
			node.call("reveal", LANTERN_TIME)
			n += 1
	return n


## Distance check against the node, or any cell of a HiddenPlatform.
static func within(n: Node3D, at: Vector3, r: float, layout: LevelLayout) -> bool:
	if n is HiddenPlatform and layout != null:
		var hp := n as HiddenPlatform
		for c in hp.cells:
			if layout.world_pos(float(c.x), float(c.y), float(hp.h)).distance_to(at) <= r:
				return true
		return false
	return n.global_position.distance_to(at) <= r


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
