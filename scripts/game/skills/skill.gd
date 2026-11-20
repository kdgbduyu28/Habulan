class_name Skill
extends RefCounted
## Base for hero skills. Each skill lives in scripts/game/skills/<id>.gd, extends Skill and
## overrides _perform(). Numbers come from data/skills.json.

const RANK_DAMAGE := 0.15 # +15% damage per rank above 1

var id := ""
var def: Dictionary
var hero: Hero
var index := 0
var remaining := 0.0


static func create(skill_id: String, p_hero: Hero, p_index: int) -> Skill:
	var path := "res://scripts/game/skills/%s.gd" % skill_id
	var script: GDScript = load(path) if ResourceLoader.exists(path) else null
	var s: Skill = script.new() if script != null else Skill.new()
	s.id = skill_id
	s.def = Db.skill(skill_id)
	s.hero = p_hero
	s.index = p_index
	return s


func unlock_level() -> int:
	return int(def.get("unlock_level", 1))


func unlocked() -> bool:
	return hero.hero_state().skill_unlocked(index)


func rank() -> int:
	return hero.hero_state().skill_rank(index)


func maxed() -> bool:
	return rank() >= HeroState.MAX_RANK


func damage_mult() -> float:
	return float(def.get("multiplier", 1.0)) * (1.0 + RANK_DAMAGE * (maxi(rank(), 1) - 1))


func bonus(key: String, fallback := 0.0) -> float:
	return float(def.get("max_rank_bonus", {}).get(key, fallback)) if maxed() else fallback


func cooldown() -> float:
	return Cooldown.effective(float(def.get("cooldown", 5.0)), maxi(rank(), 1), hero.stats.cdr)


func short_name() -> String:
	var n: String = def.get("name", id)
	var parts := n.split(" ")
	return (parts[0].substr(0, 1) + parts[1].substr(0, 1)).to_upper() if parts.size() > 1 else n.substr(0, 2).to_upper()


func can_cast() -> bool:
	return remaining <= 0.0 and not hero.dead and hero.rooted <= 0.0


func tick(delta: float) -> void:
	remaining = maxf(remaining - delta, 0.0)


func cast() -> void:
	remaining = cooldown()
	Audio.sfx("skill", hero.global_position)
	var target := hero.nearest_enemy(float(def.get("max_leap", def.get("range", 10.0))))
	if target != null:
		hero.face(target.global_position)
	_perform(target)


## Override. `target` is the nearest enemy (or null).
func _perform(_target: Node3D) -> void:
	pass


func on_shield_broken() -> void:
	pass


# --- helpers for subclasses ----------------------------------------------------------

func world() -> Node3D:
	return hero.get_parent() as Node3D


func later(seconds: float, cb: Callable) -> void:
	hero.get_tree().create_timer(seconds, false).timeout.connect(cb)


func hit_area(center: Vector3, radius: float, mult: float, stun := 0.0) -> int:
	var hits := 0
	for e in hero.enemies_within(center, radius):
		hero.deal(e, mult)
		if stun > 0.0 and is_instance_valid(e):
			e.stun(stun)
		hits += 1
	return hits


func forward_point(dist: float) -> Vector3:
	return hero.global_position + hero.face_dir * dist
