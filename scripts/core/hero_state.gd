class_name HeroState
extends RefCounted
## One roster hero's saved progress: level, gear and ability ranks.

const MAX_RANK := 5
const SLOTS := ["weapon", "armour", "accessory"]
const ABILITIES := ["shoot", "skill", "special"]

var hero_id := ""
var level := 1
var xp := 0
var equipped := {"weapon": "", "armour": "", "accessory": ""}
var ranks := {"shoot": 1, "skill": 1, "special": 1}


func _init(p_hero_id: String = "") -> void:
	hero_id = p_hero_id


## One point per level above 1, minus the ranks already bought.
func skill_points() -> int:
	var spent := 0
	for a in ABILITIES:
		spent += int(ranks[a]) - 1
	return (level - 1) - spent


## Spends a point on an ability. False at MAX_RANK, with no points, or for an unknown ability.
func rank_up(ability: String) -> bool:
	if not ability in ABILITIES or int(ranks[ability]) >= MAX_RANK or skill_points() <= 0:
		return false
	ranks[ability] = int(ranks[ability]) + 1
	return true


func display_name() -> String:
	return Db.hero_def(hero_id).get("name", hero_id.capitalize())


func to_dict() -> Dictionary:
	return {
		"hero_id": hero_id, "level": level, "xp": xp,
		"equipped": equipped.duplicate(), "ranks": ranks.duplicate(),
	}


static func from_dict(d: Dictionary) -> HeroState:
	var h := HeroState.new(str(d.get("hero_id", "")))
	h.level = clampi(int(d.get("level", 1)), 1, XpCurve.LEVEL_CAP)
	h.xp = maxi(0, int(d.get("xp", 0)))
	var eq_v: Variant = d.get("equipped", {})
	var eq: Dictionary = eq_v if eq_v is Dictionary else {}
	for s in SLOTS:
		h.equipped[s] = str(eq.get(s, ""))
	var rk_v: Variant = d.get("ranks", {})
	var rk: Dictionary = rk_v if rk_v is Dictionary else {}
	for a in ABILITIES:
		h.ranks[a] = clampi(int(rk.get(a, 1)), 1, MAX_RANK)
	# A hand-edited or corrupt save can't hold more ranks than the level paid for.
	while h.skill_points() < 0:
		var top := ""
		for a in ABILITIES:
			if int(h.ranks[a]) > 1 and (top == "" or int(h.ranks[a]) > int(h.ranks[top])):
				top = a
		h.ranks[top] = int(h.ranks[top]) - 1
	return h
