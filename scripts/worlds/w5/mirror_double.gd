class_name MirrorDouble
extends Enemy
## Mirror double (brain "mirror_double"): a figure of glass that gives back the last kind of blow it
## felt. The thing in its hand shows which: a lid (it rushes in), a sling (one shot) or cards (a fan
## of three). Totoy's timed block cracks it; revealed, it forgets what it copied.

const KINDS := {"melee": "rush", "lid": "rush", "shot": "sling", "card": "cards", "spell": "cards"}
const FIRST := {"totoy": "rush", "nene": "sling", "teks": "cards"}
const FAR := 7.5
const CRACKED := 1.5

var copy := "rush"
var _cracked_t := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("mirror_double")
	var hero := Hero.current(get_tree())
	learn(str(FIRST.get(hero.hero_id if hero != null else "", "rush")))


func learn(what: String) -> void:
	copy = what
	var lk := _elook as MirrorLook
	if lk != null:
		lk.hold(what)


func _decide(dist: float, seen: bool) -> String:
	if _state == "chase" and copy != "rush":
		if dist <= FAR and _can_see():
			return "windup"
		return "chase" if dist < float(_def.get("aggro", 11.0)) * EnemyBrain.GIVE_UP_FACTOR else "idle"
	return super._decide(dist, seen)


func _enter(next: String) -> void:
	if next == "attack" and copy != "rush":
		super._enter("recover")  # nothing to lunge with: the shots do it
		_throw()
		return
	super._enter(next)


func _throw() -> void:
	var holder := get_parent()
	if holder == null or target == null or not is_instance_valid(target):
		return
	var from := global_position + Vector3.UP * 0.8 + _forward() * 0.5
	var aim := (target.global_position + Vector3.UP * 0.7 - from).normalized()
	var cards := copy == "cards"
	var volley := {}
	Audio.sfx_at("card" if cards else "shot", from, 0.8)
	for a: float in ([-14.0, 0.0, 14.0] if cards else [0.0]):
		var info := HitInfo.new()
		info.team = "enemy"
		info.source = "spell"
		info.damage = 0
		info.damage_q = maxi(1, int(_def.get("damage_q", 3)) - (1 if cards else 0))
		info.from_pos = from
		info.attacker = self
		var p := Projectile.new()
		p.info = info
		p.dir = aim.rotated(Vector3.UP, deg_to_rad(a))
		p.team = "enemy"
		p.speed = 11.0
		p.max_range = 13.0
		p.shared_hit = volley
		p.add_visual(LevelBuilder.box_mesh(Vector3(0.24, 0.05, 0.32) if cards else Vector3(0.22, 0.22, 0.22), Vector3.ZERO, Color("#d8f6ff")))
		holder.add_child(p)
		p.global_position = from
		p.reset_physics_interpolation()


func take_hit(info: HitInfo) -> void:
	if info == null:
		return
	var hit := info
	if _cracked_t > 0.0 and info.damage > 0:
		hit = info.duplicate_info()
		hit.damage = roundi(float(info.damage) * CRACKED)
	super.take_hit(hit)
	if _alive and KINDS.has(info.source) and not is_revealed():
		learn(str(KINDS[info.source]))


func on_timed_block() -> void:
	if _alive:
		_cracked_t = 3.0
		_enter("stagger")


func reveal(seconds: float) -> void:
	super.reveal(seconds)
	learn("rush")
	_cracked_t = maxf(_cracked_t, seconds)


func _physics_process(delta: float) -> void:
	_cracked_t = maxf(0.0, _cracked_t - delta)
	super._physics_process(delta)
