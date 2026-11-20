extends Brain
## Tiyanak: lies still (untargetable) until the hero comes within 4 m, wakes, pounces for
## 1.5x damage, then fights like a swarm enemy.

const WAKE_RANGE := 4.5
const WAKE_AFTER := 8.0 # never let a room stall on a hidden tiyanak
const POUNCE_TIME := 0.35

var _state := "hidden"
var _t := 0.0
var _hidden_for := 0.0


func _init(enemy: Enemy) -> void:
	super._init(enemy)
	e.hidden = true
	e.ready.connect(_hide_pose, CONNECT_ONE_SHOT)


func _hide_pose() -> void:
	if e.anim != null:
		e.anim.hold("Skeletons_Inactive_Floor_Pose")


func physics(delta: float) -> void:
	var h := hero()
	if h == null or h.dead:
		e.stop()
		return
	match _state:
		"hidden":
			e.stop()
			_hidden_for += delta
			if e.distance_to_hero() <= WAKE_RANGE or _hidden_for >= WAKE_AFTER:
				_wake()
		"waking":
			_t -= delta
			e.stop()
			e.face(h.global_position)
			if _t <= 0.0:
				_state = "pounce"
				_t = POUNCE_TIME
				var tw := e.create_tween()
				var land := h.global_position.lerp(e.global_position, 0.25)
				tw.tween_property(e, "global_position", Vector3(land.x, 0, land.z), POUNCE_TIME)
				if e.anim != null:
					e.anim.full("Jump_Full_Short")
		"pounce":
			_t -= delta
			e.velocity = Vector3.ZERO
			if _t <= 0.0:
				_state = "fight"
				if e.distance_to_hero() <= 1.8:
					e.strike(1.5)
				e.attack_cd = 0.8
		"fight":
			if try_melee():
				return
			if e.attack_cd > float(e.def.get("attack_interval", 1.0)) - STRIKE_DELAY - 0.1:
				return
			e.walk_toward(h.global_position)
			e.velocity += separation() * 2.0


func on_hurt(_amount: int) -> void:
	if _state == "hidden":
		_wake()


func _wake() -> void:
	_state = "waking"
	e.hidden = false
	if e.anim != null:
		e.anim.release()
		e.anim.full("Skeletons_Awaken_Floor")
	_t = minf(e.anim.length("Skeletons_Awaken_Floor"), 1.2) if e.anim != null else 0.6
	Audio.sfx("ui_error", e.global_position)
