class_name StatBlock
extends RefCounted
## A hero's final numbers. Flat stats: max_hp, power, defence, hp_regen.
## The rest are fractions (0.05 = 5%); crit_mult is the full multiplier (1.5 = +50%).

const FIELDS := ["max_hp", "power", "defence", "crit_chance", "crit_mult", "attack_speed",
	"move_speed", "cdr", "lifesteal", "hp_regen", "potion_heal", "gold_find"]

var max_hp := 0.0
var power := 0.0
var defence := 0.0
var crit_chance := 0.0
var crit_mult := 1.5
var attack_speed := 0.0
var move_speed := 0.0
var cdr := 0.0
var lifesteal := 0.0
var hp_regen := 0.0
var potion_heal := 0.0
var gold_find := 0.0


func add_affix(id: String, value: float) -> void:
	if id in FIELDS:
		set(id, float(get(id)) + value)


func to_dict() -> Dictionary:
	var d := {}
	for f in FIELDS:
		d[f] = get(f)
	return d
