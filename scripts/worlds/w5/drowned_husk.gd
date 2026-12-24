class_name DrownedHusk
extends Enemy
## Drowned husk (brain "drowned"): it waits under a dark puddle, which bubbles before it rises.
## Slow, heavy, and each slam leaves water that drags at the feet. It is soaked, so a spark hits
## it twice as hard; Totoy's timed block knocks it back on its heels.

const RISE_TIME := 1.0
const SPARK_MULT := 2.0
const WATER := Color("#5aa8c8")

var _pool: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	_pool = MeshInstance3D.new()
	_pool.mesh = GroundMark.disc()
	_pool.material_override = Flood._flat(Color("#1f4a60"), 0.85)
	_pool.position.y = 0.08
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	_sink(true)


## Down in the puddle, or up out of it.
func _sink(on: bool) -> void:
	if _pool == null:
		return
	_figure.visible = not on
	_pool.visible = on
	if on:
		remove_from_group("lockable")
	elif _alive:
		add_to_group("lockable")


func is_hidden() -> bool:
	return _state == "idle"


func _alert_state() -> String:
	return "rise"


func _decide(dist: float, seen: bool) -> String:
	if _state == "rise":
		return "chase" if _state_time >= RISE_TIME else _state
	var next := super._decide(dist, seen)
	return "rise" if _state == "idle" and next == "chase" else next


func _enter(next: String) -> void:
	var prev := _state
	super._enter(next)
	_sink(next == "idle")
	match next:
		"rise":
			_pool.visible = true
			_label.visible = true
			windup_started.emit()
			Audio.sfx_at("splash", global_position, 0.7, 2.0)
			voice(0.8)
		"recover":
			if prev == "attack" and get_parent() != null:
				Audio.sfx_at("splash", global_position, 1.1)
				DragZone.drop(get_parent(), global_position + _forward() * 1.2, 1.7, 4.0, WATER)
	if prev == "rise":
		_label.visible = next == "windup"
		_figure.position.y = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _state == "rise":
		var k := clampf(_state_time / RISE_TIME, 0.0, 1.0)
		_figure.position.y = lerpf(-_figure_height(), 0.0, k)
		_pool.scale = Vector3.ONE * (1.0 + 0.15 * sin(_state_time * 22.0))


func take_hit(info: HitInfo) -> void:
	if info == null:
		return
	var hit := info
	if info.element == "spark" and info.damage > 0:
		hit = info.duplicate_info()
		hit.damage = roundi(float(info.damage) * SPARK_MULT)
		hit.stagger = maxi(hit.stagger, 6)
	super.take_hit(hit)
	if _alive and _state == "idle":
		_enter("rise")


func on_timed_block() -> void:
	if _alive and _state == "attack":
		_enter("stagger")
