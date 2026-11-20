class_name HeroStats
extends RefCounted


## Class base + growth x (level - 1) + equipped gear (base stats and affixes).
static func compute(hero: HeroState, stash: Stash) -> StatBlock:
	var s := StatBlock.new()
	var def := Db.class_def(hero.class_id)
	var base: Dictionary = def.get("base", {})
	var growth: Dictionary = def.get("growth", {})
	var lv := hero.level - 1
	s.max_hp = float(base.get("max_hp", 100)) + float(growth.get("max_hp", 0)) * lv
	s.power = float(base.get("power", 10)) + float(growth.get("power", 0)) * lv
	s.defence = float(base.get("defence", 0)) + float(growth.get("defence", 0)) * lv
	s.crit_chance = float(base.get("crit_chance", 0.05))
	s.crit_mult = float(base.get("crit_mult", 1.5))
	for slot in HeroState.SLOTS:
		var uid: String = hero.equipped.get(slot, "")
		var item := stash.get_item(uid) if uid != "" else null
		if item == null:
			continue
		var bs := item.base_stats()
		for k in bs:
			s.add_affix(k, bs[k])
		for a in item.affixes:
			s.add_affix(a.id, a.value)
	s.max_hp = maxf(s.max_hp, 1.0)
	return s


## The legendary effects a hero is wearing.
static func legendaries(hero: HeroState, stash: Stash) -> Array:
	var out: Array = []
	for slot in HeroState.SLOTS:
		var item := stash.get_item(hero.equipped.get(slot, ""))
		if item != null and item.legendary_id != "":
			out.append(item.legendary_id)
	return out
