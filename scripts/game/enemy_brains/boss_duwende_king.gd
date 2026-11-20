extends BossBrain
## Hari ng Duwende: ground slam, summons duwende (max 8 alive), and below half HP a
## spinning charge.

const MAX_SUMMONS := 8
const SPIN_TIME := 4.0

var _spin := 0.0
var _spin_tick := 0.0


func _init(enemy: Enemy) -> void:
	super._init(enemy)
	specials = ["slam", "summon"]
	special_interval = 5.5


func slam() -> void:
	slam_at(e.global_position, 3.5, 1.8, "Spellcast_Raise")


func summon() -> void:
	busy(1.0)
	e.stop()
	if e.anim != null:
		e.anim.full("Spellcast_Summon")
	var alive := 0
	for o in e.get_tree().get_nodes_in_group("enemy"):
		if o != e and o.no_rewards:
			alive += 1
	var count := mini(4, MAX_SUMMONS - alive)
	for i in count:
		var a := TAU * i / maxf(count, 1) + randf() * 0.5
		var at := e.global_position + Vector3(cos(a), 0, sin(a)) * 3.0
		var minion := Enemy.spawn(e.get_parent(), "duwende", at, e.level, false, e.loot_dungeon, "", true)
		Fx.ring(e.get_parent(), at, 1.2, Color(0.6, 0.9, 0.4, 0.8), 0.4)
		minion.attack_cd = 1.0


func on_enrage() -> void:
	specials = ["spin", "slam", "summon"]
	_next = 0
	special_cd = 0.5


func spin() -> void:
	busy(SPIN_TIME)
	_spin = SPIN_TIME
	if e.anim != null:
		e.anim.full("2H_Melee_Attack_Spinning")
	Fx.float_text(e.get_parent(), e.global_position, "!", Color("#ff6b4a"))


func busy_physics(delta: float) -> void:
	if _spin <= 0.0:
		e.stop()
		return
	_spin -= delta
	_spin_tick -= delta
	var h := hero()
	if h != null:
		e.walk_toward(h.global_position, 1.6)
	if _spin_tick <= 0.0:
		_spin_tick = 0.5
		if e.anim != null:
			e.anim.full("2H_Melee_Attack_Spinning")
		Fx.ring(e.get_parent(), e.global_position, 2.0, Color(1, 0.8, 0.3, 0.6), 0.25)
		if e.distance_to_hero() <= 2.2:
			e.strike(0.6)
