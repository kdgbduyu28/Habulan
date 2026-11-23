class_name MatriarchBrain
extends CrawlerBrain
## The Aswang Matriarch: lunges like a crawler, plus a telegraphed 3-shot spit fan every
## 4 s and a call for 3 bats every summon_every s (never more than MAX_BROOD alive).
## Both casts only start while she is chasing, so they never cut a lunge short.

const SPIT_EVERY := 4.0
const SPIT_TELEGRAPH := 0.4
const SPIT_SPREAD := 0.32  # radians between fan shots
const SPIT_SPEED := 380.0
const SUMMON_TELEGRAPH := 0.5
const SUMMON_COUNT := 3
const MAX_BROOD := 6

var _spit_cd := 2.5
var _summon_cd := 3.0
var _cast := ""
var _cast_t := 0.0
var _brood: Array = []


func tick(enemy: Enemy, hero: Node2D, delta: float) -> void:
	_spit_cd -= delta
	_summon_cd -= delta
	if _cast != "":
		enemy.velocity.x = 0.0
		enemy.play("idle")
		enemy.face_toward(hero.global_position.x)
		_cast_t -= delta
		if _cast_t <= 0.0:
			if _cast == "spit":
				_fire_fan(enemy, hero)
			else:
				_call_brood(enemy)
			_cast = ""
		return
	if phase == Phase.CHASE:
		if _spit_cd <= 0.0:
			_begin("spit", SPIT_TELEGRAPH, enemy)
			_spit_cd = SPIT_EVERY
			return
		if _summon_cd <= 0.0 and _brood_alive() < MAX_BROOD:
			_begin("summon", SUMMON_TELEGRAPH, enemy)
			_summon_cd = float(enemy.def.get("summon_every", 6.0))
			return
	super.tick(enemy, hero, delta)


func _begin(kind: String, t: float, enemy: Enemy) -> void:
	_cast = kind
	_cast_t = t
	enemy.telegraph(t)


func _fire_fan(enemy: Enemy, hero: Node2D) -> void:
	var n := maxi(int(enemy.def.get("spit", 3)), 1)
	var from := enemy.rig.muzzle_global()
	var aim := hero.global_position + Vector2(0.0, -44.0) - from
	var base := aim.angle()
	var spec := {
		"damage": maxi(1, roundi(enemy.contact_damage * 0.8)),
		"speed": SPIT_SPEED, "lifetime": 2.6, "radius": 12.0, "texture_id": "spit",
	}
	for i in n:
		var a := base + (float(i) - float(n - 1) * 0.5) * SPIT_SPREAD
		Projectile.spawn(enemy.get_parent(), from, Vector2.from_angle(a), spec, "enemy")


func _brood_alive() -> int:
	var live: Array = []
	for b in _brood:
		if is_instance_valid(b) and not b.dead:
			live.append(b)
	_brood = live
	return _brood.size()


func _call_brood(enemy: Enemy) -> void:
	var room := MAX_BROOD - _brood_alive()
	for i in mini(SUMMON_COUNT, room):
		var at := enemy.global_position + Vector2(randf_range(-90.0, 90.0), -130.0 * enemy.rig.scale.x - randf_range(0.0, 40.0))
		var bat := enemy.summon("bat", at)
		if bat != null:
			_brood.append(bat)
