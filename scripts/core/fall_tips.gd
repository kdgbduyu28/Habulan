class_name FallTips
extends RefCounted
## What got the hero and what to do about it: the line on the dark screen after a fall
## (data/tips.json). Keys, most exact first: "<kind>:<state>", what the blow was ("ring", "wave"),
## "<kind>", the enemy's `brain`, "enemy". "<key>@<hero>" is one hero's own answer.

const PATH := "res://data/tips.json"
## Falls in one level before Story difficulty is mentioned.
const STORY_AFTER := 4


static func table() -> Dictionary:
	return Db.load_json(PATH) as Dictionary


## `what` is a cause without a blow ("fall", "corruption", "smoke"), or "".
static func tip(info: HitInfo, hero_id: String, what := "") -> String:
	var keys: Array[String] = [what]
	if info != null:
		var by: Enemy = info.attacker as Enemy if info.attacker != null and is_instance_valid(info.attacker) else null
		if by != null:
			keys.append("%s:%s" % [by.kind, by.state()])
		keys.append(info.source)
		if by != null:
			keys.append_array([by.kind, str(Db.enemy(by.kind).get("brain", ""))])
		keys.append("enemy")
	var all := table()
	for k in keys:
		for full: String in [k + "@" + hero_id, k]:
			if k != "" and all.has(full):
				return str(all[full])
	return ""
