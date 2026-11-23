class_name LobbyMath
extends RefCounted
## Pure helpers for the lobby and world map: colours, stage card states, formatting.

const HERO_COLORS := {
	"totoy": Color("#c0392b"), "nene": Color("#e0a52a"), "teks": Color("#7b3fc4"),
}
## Flat stage-card colour per world (used when no stage picture is present).
const WORLD_COLORS := [
	Color("#2f6b3f"), Color("#9a6a2c"), Color("#5a6f93"),
	Color("#3f7a5a"), Color("#8a8f9c"), Color("#6b2a4a"),
]
const AMBER := Color("#e8a030")
const SLOT_NAMES := {"weapon": "Weapon", "armour": "Armour", "accessory": "Accessory"}

enum CardState { OPEN, CLEARED, LOCKED, COMING_SOON }


static func hero_color(hero_id: String) -> Color:
	return HERO_COLORS.get(hero_id, UiKit.ACCENT)


static func world_color(world_n: int) -> Color:
	return WORLD_COLORS[clampi(world_n - 1, 0, WORLD_COLORS.size() - 1)]


## Green when your power meets the stage's recommendation, amber when below it.
static func power_color(have: int, recommended: int) -> Color:
	return UiKit.OK if have >= recommended else AMBER


## How a stage card looks: worlds that are not open are "coming soon", a cleared stage is
## CLEARED, a playable one OPEN, anything else LOCKED.
static func card_state(progress: Progress, stage_id: String) -> CardState:
	var w := Progress.world_of(stage_id)
	if w <= 0 or not bool(Db.world(w).get("open", false)):
		return CardState.COMING_SOON
	if progress.cleared.has(stage_id):
		return CardState.CLEARED
	return CardState.OPEN if progress.is_unlocked(stage_id) else CardState.LOCKED


static func is_playable(state: CardState) -> bool:
	return state == CardState.OPEN or state == CardState.CLEARED


## Target of a quest goal for the progress bar.
static func goal_target(goal: Dictionary) -> int:
	match str(goal.get("type", "")):
		"free_villagers", "kill":
			return int(goal.get("count", 1))
		"stage_stars", "world_stars":
			return int(goal.get("stars", 1))
	return 1


## True when any visible quest can be claimed (the red dot on the Quests button).
static func has_claimable(save: SaveGame) -> bool:
	for q in Quests.visible(save):
		if bool(q.get("done", false)):
			return true
	return false


## 75.4 -> "1:15"; 0 or less -> "-".
static func format_time(seconds: float) -> String:
	if seconds <= 0.0:
		return "-"
	var s := roundi(seconds)
	return "%d:%02d" % [s / 60, s % 60]


## One row of the hidden stats panel for a stage's saved numbers (raw may be {}).
static func stats_row(raw: Dictionary) -> Dictionary:
	var clears := int(raw.get("clears", 0))
	var heroes_v: Variant = raw.get("heroes", {})
	var heroes: Dictionary = heroes_v if heroes_v is Dictionary else {}
	var parts: Array = []
	for id in Roster.HERO_IDS:
		parts.append("%s %d" % [str(id).capitalize(), int(heroes.get(id, 0))])
	return {
		"attempts": int(raw.get("attempts", 0)),
		"clears": clears,
		"avg": format_time(float(raw.get("clear_time_total", 0.0)) / clears) if clears > 0 else "-",
		"best": format_time(float(raw.get("best_time", 0.0))),
		"deaths": int(raw.get("deaths", 0)),
		"heroes": "  ".join(parts),
	}
