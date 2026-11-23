class_name HeroKit
extends Node
## Base kit (child of Hero): Shoot / Skill / Special, charges, cooldown and power-ups.
## Subclasses (kits/<hero_id>_kit.gd) override _fire / _do_skill / _do_special and read their
## numbers from Db.hero_def(id).abilities. Hero calls update_input() every physics frame.

signal special_changed(n: int)
signal cooldown_changed(left: float, total: float)
signal power_changed(kind: String, shots: int)

var hero: Hero
var hero_id := ""
var stats: StatBlock
var ranks := {"shoot": 1, "skill": 1, "special": 1}
var abilities := {}
var fx_root: Node2D
var camera: Node
var specials_left := 0
var specials_max := 3
var power_kind := ""
var power_shots := 0
var rng := RandomNumberGenerator.new()

var _shoot_cd := 0.0
var _skill_left := 0.0
var _skill_total := 0.0


## Builds the kit for the hero's id and hangs it on the hero.
static func attach(h: Hero, p_fx: Node2D, p_camera: Node) -> HeroKit:
	# By class_name, not a preload map: a preload of the subclasses from this base script
	# would be a cyclic preload (each kit extends HeroKit).
	var k: HeroKit
	match h.hero_id:
		"totoy":
			k = TotoyKit.new()
		"nene":
			k = NeneKit.new()
		"teks":
			k = TeksKit.new()
		_:
			return null
	k.name = "Kit"
	k.setup(h, p_fx, p_camera)
	h.add_child(k)
	h.kit = k
	return k


func setup(p_hero: Hero, p_fx: Node2D, p_camera: Node) -> void:
	hero = p_hero
	hero_id = p_hero.hero_id
	stats = p_hero.stats if p_hero.stats != null else Game.stats(hero_id)
	fx_root = p_fx
	camera = p_camera
	abilities = Db.hero_def(hero_id).get("abilities", {})
	var hs: HeroState = Game.save.roster.hero(hero_id)
	if hs != null:
		ranks = hs.ranks
	specials_max = HeroStats.special_max(int(ranks.get("special", 1)))
	specials_left = specials_max
	rng.randomize()


# --- pure helpers (tested) -----------------------------------------------------------------

## Angles in radians, evenly spread across +-half_deg (count 1 = straight, 3/12 = -12,0,+12).
static func spread_angles(count: int, half_deg: float) -> Array[float]:
	var out: Array[float] = []
	if count <= 1:
		out.append(0.0)
		return out
	for i in count:
		out.append(deg_to_rad(lerpf(-half_deg, half_deg, float(i) / float(count - 1))))
	return out


## Seconds between shots: attack speed shortens it, rapid fire scales it further.
static func fire_interval(base: float, attack_speed: float, rapid_mult := 1.0) -> float:
	return base * rapid_mult / (1.0 + maxf(attack_speed, 0.0))


# --- input / state -----------------------------------------------------------------------

func update_input(shoot_held: bool, skill_pressed: bool, special_pressed: bool, delta: float) -> void:
	_shoot_cd = maxf(_shoot_cd - delta, 0.0)
	if _skill_left > 0.0:
		_skill_left = maxf(_skill_left - delta, 0.0)
		cooldown_changed.emit(_skill_left, _skill_total)
	_tick(delta)
	if hero == null or hero.dead:
		return
	if skill_pressed:
		skill()
	if special_pressed:
		special()
	if shoot_held:
		shoot(hero.aim)


## Subclass per-frame hook (zones, buffs).
func _tick(_delta: float) -> void:
	pass


func shoot(aim: Vector2) -> void:
	if hero == null or hero.dead or _shoot_cd > 0.0:
		return
	var a: Dictionary = abilities.get("shoot", {})
	var rapid := power_kind == "power_rapid"
	_shoot_cd = fire_interval(float(a.get("interval", 0.3)), stats.attack_speed,
		float(_power_def().get("interval_mult", 1.0)) if rapid else 1.0)
	_fire(aim)
	Audio.sfx("shot")
	if hero.rig != null:
		hero.rig.play("shoot")
	_spend_power_shot()


func skill() -> void:
	if hero == null or hero.dead or _skill_left > 0.0:
		return
	var a: Dictionary = abilities.get("skill", {})
	_skill_total = Cooldown.effective(float(a.get("cd", 5.0)), int(ranks.get("skill", 1)), stats.cdr)
	_skill_left = _skill_total
	cooldown_changed.emit(_skill_left, _skill_total)
	_do_skill()
	Audio.sfx("skill")
	if hero.rig != null:
		hero.rig.play("shoot")


func special() -> void:
	if hero == null or hero.dead or specials_left <= 0:
		return
	specials_left -= 1
	special_changed.emit(specials_left)
	_do_special()
	Audio.sfx("special")
	if hero.rig != null:
		hero.rig.play("shoot")


## Pickup hook: adds n special charges, up to the max.
func refill_special(n := 1) -> void:
	specials_left = mini(specials_left + n, specials_max)
	special_changed.emit(specials_left)


## Pickup hook: kind is power_rapid / power_spread / power_heavy (replaces the current one).
func apply_power(kind: String) -> void:
	var def: Dictionary = Db.heroes().get("powerups", {}).get(kind, {})
	if def.is_empty():
		return
	power_kind = kind
	power_shots = int(def.get("shots", 20))
	power_changed.emit(power_kind, power_shots)


## Life lost / respawn: cancel active zones (Patintero Line, Spinning Defense), reset the
## skill cooldown and refill the specials to at least the rank's maximum.
func reset_for_respawn() -> void:
	if fx_root != null:
		for n in fx_root.get_children():
			if n is Zone:
				n.queue_free()
	_skill_left = 0.0
	cooldown_changed.emit(0.0, _skill_total)
	specials_max = maxi(specials_max, HeroStats.special_max(int(ranks.get("special", 1))))
	specials_left = maxi(specials_left, specials_max)
	special_changed.emit(specials_left)


func cooldown_left() -> float:
	return _skill_left


# --- subclass hooks ----------------------------------------------------------------------

func _fire(_aim: Vector2) -> void:
	pass


func _do_skill() -> void:
	pass


func _do_special() -> void:
	pass


# --- helpers for subclasses --------------------------------------------------------------

func _power_def() -> Dictionary:
	return Db.heroes().get("powerups", {}).get(power_kind, {}) if power_kind != "" else {}


func _spend_power_shot() -> void:
	if power_kind == "":
		return
	power_shots -= 1
	if power_shots <= 0:
		power_kind = ""
		power_shots = 0
	power_changed.emit(power_kind, power_shots)


## One rolled hit: power x ability mult x rank mult, with crits.
func damage(mult: float, rank_key: String) -> int:
	var rank := int(ranks.get(rank_key, 1))
	return int(CombatMath.roll_hit(stats.power, mult * HeroStats.ability_mult(rank), 0.0,
		stats.crit_chance, stats.crit_mult, rng).amount)


func muzzle() -> Vector2:
	if hero.rig != null:
		return hero.rig.muzzle_global()
	return hero.global_position + Vector2(24.0 * hero.facing, -60.0)


## Fires a Shoot volley honouring the power-up: spread = 3 ways, heavy = x2 damage and x1.5
## radius. `a` is the ability dict, `spec` the projectile spec (damage is filled in here).
func fire_volley(aim: Vector2, a: Dictionary, spec: Dictionary) -> void:
	var pw := _power_def()
	var dmg_mult := float(a.get("mult", 1.0))
	var s := spec.duplicate()
	if power_kind == "power_heavy":
		dmg_mult *= float(pw.get("mult", 2.0))
		s["radius"] = float(s.get("radius", 10.0)) * float(pw.get("radius", 1.5))
	var angles: Array[float] = [0.0]
	if power_kind == "power_spread":
		angles = spread_angles(int(pw.get("ways", 3)), float(pw.get("spread_deg", 12.0)))
	var at := muzzle()
	for ang in angles:
		s["damage"] = damage(dmg_mult, "shoot")
		Projectile.spawn(fx_root, at, aim.rotated(ang), s, "hero")
