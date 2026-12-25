class_name DarkBurst
extends Node3D
## A circle that fills on the floor and then goes off: the hero is hurt only if still inside when
## it is full. Dead corrupted things, the Seal Warden and Hari ng Kadiliman all use it.

signal burst

const SHOW := 0.35
const VIOLET := Color("#c76bff")

var time := 1.0
var damage_q := 2
var attacker: Object = null

var _t := 0.0
var _done := false
var _ring: GlowRing = null
var _spike: MeshInstance3D = null


static func at(parent: Node, pos: Vector3, r: float, seconds: float, quarters: int, by: Object = null) -> DarkBurst:
	var b := DarkBurst.new()
	b.time = maxf(0.1, seconds)
	b.damage_q = quarters
	b.attacker = by
	b._ring = GlowRing.make(r, VIOLET)
	b.add_child(b._ring)
	b._spike = MeshInstance3D.new()
	var pen := MeshPen.new()
	for i in 7:
		var a := TAU * float(i) / 7.0
		var out := Vector3(cos(a), 0, sin(a)) * r * 0.55
		pen.tube([out, out * 1.25 + Vector3.UP * (0.8 + r * 0.35)], 0.16, 0.0, 5, Color("#2a1238"), 0.1, 0.9)
	pen.tube([Vector3.ZERO, Vector3.UP * (1.2 + r * 0.5)], 0.26, 0.0, 6, Color("#3b1a52"), 0.1, 0.9)
	b._spike.mesh = pen.commit(Flora.material(Color.WHITE, 0.4))
	b._spike.visible = false
	b.add_child(b._spike)
	b.add_to_group("dark_burst")
	parent.add_child(b)
	b.global_position = pos
	return b


func radius() -> float:
	return _ring.radius


func _physics_process(delta: float) -> void:
	_t += delta
	if not _done:
		_ring.set_fill(_t / time)
		if _t >= time:
			_go()
		return
	_spike.scale.y = maxf(0.01, 1.0 - (_t - time) / SHOW)
	if _t >= time + SHOW:
		queue_free()


func _go() -> void:
	_done = true
	_ring.visible = false
	_spike.visible = true
	burst.emit()
	Audio.sfx_at("dark_burst", global_position, randf_range(0.92, 1.08))
	var hero := Hero.current(get_tree())
	if hero == null or not _ring.holds(hero.global_position):
		return
	var info := HitInfo.new()
	info.source = "burst"
	info.damage_q = damage_q
	info.damage = 0
	info.from_pos = global_position
	info.team = "enemy"
	info.unblockable = true
	info.attacker = attacker if is_instance_valid(attacker) else null  # it may be long gone
	var away := hero.global_position - global_position
	away.y = 0.0
	info.knock = away.normalized() * 5.0
	hero.take_hit(info)
