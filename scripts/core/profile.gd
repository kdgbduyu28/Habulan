class_name Profile
extends RefCounted
## The one player level shared by all three heroes, its XP, and the heart maximum (in
## quarters). Pure logic. Hearts grow only from heart containers and pieces, never from levels.

const LEVEL_CAP := 24
const START_QUARTERS := 12
const CONTAINER_QUARTERS := 4
const PIECES_PER_CONTAINER := 4
const STAMINA_PER_LEVEL := 5.0
const FOCUS_PER_LEVEL := 5.0
const DAMAGE_PER_LEVEL := 0.03

var level := 1
var xp := 0
var max_quarters := START_QUARTERS
var heart_pieces := 0


## XP needed to go from level `lv` to `lv + 1`: 60, 100, 140, ...
static func xp_to_next(lv: int) -> int:
	return 60 + 40 * (maxi(1, lv) - 1)


## Adds XP and returns the levels gained. At the cap, extra XP is discarded.
func add_xp(n: int) -> int:
	if level >= LEVEL_CAP:
		xp = 0
		return 0
	if n <= 0:
		return 0
	xp += n
	var gained := 0
	while level < LEVEL_CAP and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	if level >= LEVEL_CAP:
		xp = 0
	return gained


## True when this piece completed a container (4 pieces -> +4 max quarters).
func add_heart_piece() -> bool:
	heart_pieces += 1
	if heart_pieces >= PIECES_PER_CONTAINER:
		heart_pieces -= PIECES_PER_CONTAINER
		add_container()
		return true
	return false


func add_container() -> void:
	max_quarters += CONTAINER_QUARTERS


func bonus_stamina() -> float:
	return STAMINA_PER_LEVEL * float(level - 1)


func bonus_focus() -> float:
	return FOCUS_PER_LEVEL * float(level - 1)


## Damage dealt multiplier: +3 % per level above 1.
func damage_mult() -> float:
	return 1.0 + DAMAGE_PER_LEVEL * float(level - 1)


func to_dict() -> Dictionary:
	return {"level": level, "xp": xp, "max_quarters": max_quarters, "heart_pieces": heart_pieces}


static func from_dict(d: Dictionary) -> Profile:
	var p := Profile.new()
	p.level = clampi(int(d.get("level", 1)), 1, LEVEL_CAP)
	p.xp = 0 if p.level >= LEVEL_CAP else clampi(int(d.get("xp", 0)), 0, xp_to_next(p.level) - 1)
	p.max_quarters = maxi(START_QUARTERS, int(d.get("max_quarters", START_QUARTERS)))
	p.heart_pieces = clampi(int(d.get("heart_pieces", 0)), 0, PIECES_PER_CONTAINER - 1)
	return p
