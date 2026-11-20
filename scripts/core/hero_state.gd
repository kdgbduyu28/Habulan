class_name HeroState
extends RefCounted
## One roster hero's saved progress: level, gear, story and dungeon record.

const UNLOCK_LEVELS := [1, 3, 6]
const MAX_RANK := 5
const SLOTS := ["weapon", "armour", "amulet"]

var class_id := ""
var level := 1
var xp := 0
var equipped := {"weapon": "", "armour": "", "amulet": ""}
var story_seen := {}   # scene id -> true
var story_flags := {}  # flag -> true
var clears := {}       # dungeon id -> {best_time: float, count: int}


func _init(p_class_id: String = "") -> void:
	class_id = p_class_id


func skill_unlocked(i: int) -> bool:
	return i >= 0 and i < UNLOCK_LEVELS.size() and level >= UNLOCK_LEVELS[i]


## 0 while locked, then 1 at the unlock level, +1 every 3 levels, capped at 5.
func skill_rank(i: int) -> int:
	if not skill_unlocked(i):
		return 0
	return clampi(1 + (level - UNLOCK_LEVELS[i]) / 3, 1, MAX_RANK)


func skill_id(i: int) -> String:
	var skills: Array = Db.class_def(class_id).get("skills", [])
	return skills[i] if i >= 0 and i < skills.size() else ""


func has_cleared(dungeon_id: String) -> bool:
	return clears.has(dungeon_id)


func display_name() -> String:
	return Db.class_def(class_id).get("name", class_id.capitalize())


func to_dict() -> Dictionary:
	return {
		"class_id": class_id, "level": level, "xp": xp, "equipped": equipped.duplicate(),
		"story_seen": story_seen.duplicate(), "story_flags": story_flags.duplicate(),
		"clears": clears.duplicate(true),
	}


static func from_dict(d: Dictionary) -> HeroState:
	var h := HeroState.new(str(d.get("class_id", "")))
	h.level = clampi(int(d.get("level", 1)), 1, XpCurve.LEVEL_CAP)
	h.xp = maxi(0, int(d.get("xp", 0)))
	var eq: Dictionary = d.get("equipped", {})
	for s in SLOTS:
		h.equipped[s] = str(eq.get(s, ""))
	h.story_seen = d.get("story_seen", {}).duplicate()
	h.story_flags = d.get("story_flags", {}).duplicate()
	h.clears = d.get("clears", {}).duplicate(true)
	return h
