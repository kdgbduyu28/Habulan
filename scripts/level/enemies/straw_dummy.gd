class_name StrawDummy
extends Enemy
## A straw figure for the practice yard. It takes any blow, never falls and never moves. A sparring
## one swings a slow stick at whoever stands close, for a quarter of a heart, so blocks and
## counters can be practised too. It isn't in data/enemies.json: it is no halimaw.

signal struck(info: HitInfo)

const TOUGH := 9999
const DEF := {
	"name": "Straw dummy", "brain": "melee", "color": "#c9a24b", "hp": TOUGH, "speed": 0.0, "aggro": 2.6,
	"attack_range": 1.9, "windup": 0.9, "recover": 1.5, "damage_q": 1, "poise": 40, "swing_radius": 1.7,
	"swing_arc": 80.0, "lunge_speed": 0.0,
}

## Whether it swings back.
var spars := false


func setup(_kind: String) -> void:
	kind = "straw_dummy"
	_def = DEF.duplicate()
	hp = TOUGH
	max_hp = TOUGH
	poise = int(_def.poise)
	max_poise = poise
	_def_fast = _def.duplicate()
	if _ready_done:
		_build_figure()


func voice(_pitch := 1.0, _db := 0.0) -> void:
	pass  # straw


func _uses_nav() -> bool:
	return false


func _make_look() -> EnemyLook:
	var l := DummyLook.new()
	l.armed = spars
	return l


func _figure_height() -> float:
	return 1.5


func _decide(dist: float, seen: bool) -> String:
	if spars:
		return super._decide(dist, seen)
	return "idle" if _state != "stagger" or _state_time >= EnemyBrain.STAGGER_TIME else "stagger"


## Rooted: it only turns to face the hero while it is up to something.
func _move(delta: float) -> void:
	if spars and _state == "chase":
		_face_target()
	velocity = Vector3(0.0, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, 0.0)
	move_and_slide()


func take_hit(info: HitInfo) -> void:
	hp = max_hp
	super.take_hit(info)
	hp = max_hp
	struck.emit(info)
