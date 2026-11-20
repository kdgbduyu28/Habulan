extends BossBrain
## Higanteng Tiyanak: burrows and bursts out under the hero, screams (knockback ring),
## and frenzies below 40% HP.

const BURROW_TIME := 1.0
const SCREAM_RADIUS := 4.0

var _frenzy := false


func _init(enemy: Enemy) -> void:
	super._init(enemy)
	specials = ["burrow", "scream"]
	special_interval = 5.0


func enrage_at() -> float:
	return 0.4


func on_enrage() -> void:
	_frenzy = true
	e.speed *= 1.4
	e.def = e.def.duplicate()
	e.def["attack_interval"] = float(e.def.get("attack_interval", 1.4)) * 0.7
	Fx.float_text(e.get_parent(), e.global_position, "WAAAH!", Color("#ff6b4a"))


func speed_mult() -> float:
	return 1.15 if _frenzy else 1.0


func burrow() -> void:
	var h := hero()
	if h == null:
		return
	busy(BURROW_TIME + TELEGRAPH_TIME + 0.4)
	e.stop()
	e.hidden = true
	var tw := e.create_tween()
	tw.tween_property(e.model, "position:y", -2.5, 0.4)
	e.get_tree().create_timer(BURROW_TIME, false).timeout.connect(_emerge_target)


func _emerge_target() -> void:
	if not is_instance_valid(e) or e.dead:
		return
	var h := hero()
	var at := h.global_position if h != null else e.global_position
	e.global_position = Vector3(at.x, 0, at.z)
	slam_at(at, 2.5, 2.0)
	e.get_tree().create_timer(TELEGRAPH_TIME, false).timeout.connect(_surface)


func _surface() -> void:
	if not is_instance_valid(e) or e.dead:
		return
	e.hidden = false
	var tw := e.create_tween()
	tw.tween_property(e.model, "position:y", 0.0, 0.2)
	if e.anim != null:
		e.anim.full("Jump_Full_Short")


func scream() -> void:
	slam_at(e.global_position, SCREAM_RADIUS, 1.0, "Taunt")
	e.get_tree().create_timer(TELEGRAPH_TIME, false).timeout.connect(_push)


func _push() -> void:
	if not is_instance_valid(e) or e.dead:
		return
	var h := hero()
	if h == null or e.distance_to_hero() > SCREAM_RADIUS:
		return
	var away := h.global_position - e.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(0, 0, 1)
	var tw := h.create_tween()
	tw.tween_property(h, "global_position", h.global_position + away.normalized() * 2.5, 0.2)
