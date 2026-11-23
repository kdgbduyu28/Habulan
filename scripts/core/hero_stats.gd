class_name HeroStats
extends RefCounted


## Hero base + growth x (level - 1) + equipped gear (base stats and affixes).
static func compute(hero: HeroState, stash: Stash) -> StatBlock:
	var s := StatBlock.new()
	var def := Db.hero_def(hero.hero_id)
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


## Rough strength number for a build: shown on hero cards and stage recommendations.
static func power_rating(s: StatBlock) -> int:
	return roundi(s.max_hp * 0.1 + s.power * 2.0 + s.defence * 0.5)


## Damage multiplier of an ability at a rank: +10% per rank above 1.
static func ability_mult(rank: int) -> float:
	return 1.0 + 0.1 * (rank - 1)


## Special charges a hero can hold: 3, +1 at rank 3, +1 at rank 5.
static func special_max(rank: int) -> int:
	return 3 + int(rank >= 3) + int(rank >= 5)
