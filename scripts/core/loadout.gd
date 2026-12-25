class_name Loadout
extends RefCounted
## What a hero brings into a level: heroes.json plus the shared profile, Tao's upgrades, the hero's skills, the
## equipped charms and the difficulty, resolved to the numbers Hero, Vitals and the kit use.
## Pure: build() only reads the save.

const BASE_STAMINA := 100.0
const BASE_FOCUS := 100.0
const STORY_TAKEN_MULT := 0.5
## The Burrow Charm (the Duwende King's reward) once owned: a cheaper, longer dodge for every hero.
const BURROW_CHARM := "burrow_charm"
const BURROW_DODGE_COST := -5.0
const BURROW_DODGE_MULT := 1.25
const SPELLS: PackedStringArray = ["reveal", "spark", "gust", "ward"]

var hero_id := ""
## heroes.json kit_stats with the upgrade effects applied (and the final dodge_cost).
var kit_stats: Dictionary = {}
var max_quarters := Profile.START_QUARTERS
var stamina_max := BASE_STAMINA
## Teks only (0 for the others): 100 + profile bonus + Teks focus.
var focus_max := 0.0
## Outgoing damage multiplier (player level).
var damage_mult := 1.0
## Damage taken multiplier: hero x iron charm x difficulty.
var taken_mult := 1.0
var dodge_cost := 25.0
## Dodge speed multiplier (the Burrow Charm).
var dodge_mult := 1.0
## The hero's quick slot item ids, cut to the slot count.
var quick: Array = []


static func build(save: SaveGame, id: String) -> Loadout:
	var lo := Loadout.new()
	lo.hero_id = id
	var def := Db.hero_def(id)
	var base: Variant = def.get("kit_stats", {})
	var ks: Dictionary = (base as Dictionary).duplicate(true) if base is Dictionary else {}
	var up := Upgrades.effects_for(save, id)
	var sk := Skills.effects_for(save, id)
	Upgrades.merge_effect(up, sk)
	var mul: Dictionary = up.mul
	for k in mul:
		var m := float(mul[k])
		if k == "spell_cost":
			for spell in SPELLS:
				var key := spell + "_cost"
				if ks.has(key):
					ks[key] = float(ks[key]) * m
		elif ks.has(k):
			ks[k] = float(ks[k]) * m
	var add: Dictionary = up.add
	for k in add:
		if str(k).begins_with("move_"):
			ks[k] = float(add[k])  # a new move: the kits and Hero ask for it by name
		elif ks.has(k):
			ks[k] = maxf(0.0, float(ks[k]) + float(add[k]))
	var charms := Charms.effects_for(save, id)
	lo.max_quarters = save.profile.max_quarters + int((charms.add as Dictionary).get("max_quarters", 0)) \
			+ int(add.get("max_quarters", 0))
	lo.stamina_max = BASE_STAMINA + save.profile.bonus_stamina() + float(add.get("stamina_max", 0.0))
	if str(def.get("kit", "")) == "teks":
		lo.focus_max = BASE_FOCUS + save.profile.bonus_focus() + float(add.get("focus_max", 0.0))
	lo.damage_mult = save.profile.damage_mult()
	lo.taken_mult = float(def.get("damage_taken_mult", 1.0)) \
			* float((charms.mul as Dictionary).get("damage_taken", 1.0)) * float(mul.get("damage_taken", 1.0))
	if str(save.settings.get("difficulty", "normal")) == "story":
		lo.taken_mult *= STORY_TAKEN_MULT
	lo.dodge_cost = maxf(0.0, float(ks.get("dodge_cost", 25.0)) + float((charms.add as Dictionary).get("dodge_cost", 0.0))
			+ (BURROW_DODGE_COST if save.upgrades.has(BURROW_CHARM) else 0.0))
	lo.dodge_mult = (BURROW_DODGE_MULT if save.upgrades.has(BURROW_CHARM) else 1.0) * float(mul.get("dodge_mult", 1.0))
	ks["dodge_cost"] = lo.dodge_cost
	lo.kit_stats = ks
	var q: Variant = save.quick.get(id, [])
	if q is Array:
		lo.quick = (q as Array).slice(0, Upgrades.quick_slots(save))
	return lo


## The loadout of a fresh save (level 1, nothing bought): tests and the CLI.
static func default(id: String) -> Loadout:
	return build(SaveGame.new(), id)
