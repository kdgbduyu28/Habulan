class_name Item
extends RefCounted
## One piece of gear. Bases are in data/item_bases.json, affixes in data/affixes.json.

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

const RARITY_NAMES := ["Common", "Rare", "Epic", "Legendary"]
const RARITY_COLORS := [Color("#e8e8e8"), Color("#4aa3ff"), Color("#b05cff"), Color("#ff9a2e")]
const LEVEL_SCALE := 0.12

var uid := ""
var base_id := ""
var rarity := Rarity.COMMON
var item_level := 1
var affixes: Array = [] # of {id: String, value: float}
var legendary_id := ""


func base() -> Dictionary:
	return Db.item_bases().get(base_id, {})


func slot() -> String:
	return base().get("slot", "")


func allowed_classes() -> Array:
	return base().get("classes", [])


func can_equip(class_id: String) -> bool:
	return class_id in allowed_classes()


func level_factor() -> float:
	return 1.0 + LEVEL_SCALE * (item_level - 1)


## The base "power" stat at this item level (0 for armour/amulets without power).
func base_power() -> float:
	return float(base().get("stats", {}).get("power", 0.0)) * level_factor()


## Every base stat at this item level. Negative stats (e.g. heavy armour's move speed) don't scale.
func base_stats() -> Dictionary:
	var out := {}
	var stats: Dictionary = base().get("stats", {})
	for k in stats:
		var v := float(stats[k])
		out[k] = v * level_factor() if v > 0.0 and k in ["power", "defence", "max_hp"] else v
	return out


func color() -> Color:
	return RARITY_COLORS[rarity]


func display_name() -> String:
	if rarity == Rarity.LEGENDARY and legendary_id != "":
		return Db.legendaries().get(legendary_id, {}).get("name", base().get("name", base_id))
	return base().get("name", base_id)


func legendary_text() -> String:
	return Db.legendaries().get(legendary_id, {}).get("label", "") if legendary_id != "" else ""


## Human-readable affix lines, e.g. "+12 Max HP", "+4% Crit Chance".
func affix_lines() -> Array:
	var lines: Array = []
	for a in affixes:
		var def: Dictionary = Db.affixes().get(a.id, {})
		if def.get("fmt", "flat") == "pct":
			lines.append("+%d%% %s" % [roundi(a.value * 100.0), def.get("label", a.id)])
		else:
			lines.append("+%s %s" % [_num(a.value), def.get("label", a.id)])
	return lines


func base_lines() -> Array:
	var lines: Array = []
	var s := base_stats()
	for k in s:
		var label: String = Db.affixes().get(k, {}).get("label", k.capitalize())
		if k == "move_speed":
			lines.append("%d%% %s" % [roundi(s[k] * 100.0), label])
		else:
			lines.append("%s %s" % [_num(s[k]), label])
	return lines


static func _num(v: float) -> String:
	return str(roundi(v)) if absf(v - roundf(v)) < 0.05 or absf(v) >= 10.0 else "%.1f" % v


func to_dict() -> Dictionary:
	return {
		"uid": uid, "base_id": base_id, "rarity": rarity, "item_level": item_level,
		"affixes": affixes.duplicate(true), "legendary_id": legendary_id,
	}


static func from_dict(d: Dictionary) -> Item:
	var i := Item.new()
	i.uid = str(d.get("uid", ""))
	i.base_id = str(d.get("base_id", ""))
	i.rarity = clampi(int(d.get("rarity", 0)), 0, 3)
	i.item_level = maxi(1, int(d.get("item_level", 1)))
	for a in d.get("affixes", []):
		i.affixes.append({"id": str(a.id), "value": float(a.value)})
	i.legendary_id = str(d.get("legendary_id", ""))
	return i
