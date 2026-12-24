class_name Playtime
extends RefCounted
## First-time play estimate for a level, in minutes: an explorer walks the path at run speed
## divided by WALK_FACTOR, plus fixed allowances for fights, puzzles and talking. Used by the
## level-length targets (TARGETS) and tools/dev/playtime_table.gd.

const WALK_FACTOR := 2.2
const PER_ENEMY_S := 12.0
const PER_ELITE_S := 35.0
const PER_ENCOUNTER_S := 30.0
const PER_PUZZLE_S := 45.0
const PER_NPC_S := 20.0
const PER_BOSS_S := 150.0
const DEFAULT_RUN_SPEED := 5.5
## Hero combat-time multiplier: scales combat time only (above 1.0 means fights take longer than for totoy).
const KILL_SPEED := {"totoy": 1.0, "nene": 1.15, "teks": 1.1}
const PUZZLE_TYPES: PackedStringArray = ["switch", "plate", "block", "lever", "brazier", "sluice"]
const TARGETS := {
	"1-1": [8, 12], "1-2": [8, 12], "1-3": [8, 12], "1-4": [8, 12], "1-D": [8, 12], "1-B": [3, 5],
	"2-1": [8, 12], "2-2": [8, 13], "2-3": [10, 15], "2-4": [10, 15], "2-D": [8, 12], "2-B": [3, 5],
}


## TARGETS and the packs' own.
static func targets() -> Dictionary:
	return WorldPacks.dict("playtime", TARGETS)


static func estimate_minutes(l: LevelLayout, hero_id: String) -> float:
	var run_speed := float(Db.heroes().get(hero_id, {}).get("speed_run", DEFAULT_RUN_SPEED))
	var kill_mult := float(KILL_SPEED.get(hero_id, 1.0))
	var walk_s := _path_cells(l) * l.cell / (run_speed / WALK_FACTOR)
	var combat_s := 0.0
	var other_s := 0.0
	for m in l.markers_of("enemy"):
		var kind: Dictionary = Db.enemies().get(str(m.get("kind", "")), {})
		var brain := str(kind.get("brain", ""))
		if brain.begins_with("boss"):
			combat_s += PER_BOSS_S
		elif bool(m.get("elite", false)) or bool(kind.get("elite", false)) or brain == "nest":
			combat_s += PER_ELITE_S
		else:
			combat_s += PER_ENEMY_S
	combat_s += l.markers_of("nest").size() * PER_ELITE_S
	combat_s += l.markers_of("encounter").size() * PER_ENCOUNTER_S
	for t in PUZZLE_TYPES:
		other_s += l.markers_of(t).size() * PER_PUZZLE_S
	other_s += l.markers_of("npc").size() * PER_NPC_S
	return (walk_s + combat_s * kill_mult + other_s) / 60.0


static func _path_cells(l: LevelLayout) -> int:
	var n := 0
	for row in l.depth:
		for col in l.width:
			if bool(l.cell_at(col, row).get("path", false)):
				n += 1
	return n
