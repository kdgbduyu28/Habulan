class_name ArenaSmoke
extends Node3D
## The Kapre's smoke over the arena, with one clear lane through it that fireflies drift along.
## Standing in it is harmless for GRACE seconds; then the hero coughs, one quarter each COUGH.

const LANE := 1.9
const GRACE := 1.4
const COUGH := 1.7
const LIFE := 9.0
const FADE := 0.9

var radius := 11.0
var lane_dir := Vector3.RIGHT

var _t := 0.0
var _life := LIFE
var _in := 0.0
var _puffs: MultiMeshInstance3D = null
var _flies: MultiMeshInstance3D = null


func _ready() -> void:
	add_to_group("arena_smoke")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var side := lane_dir.cross(Vector3.UP)
	var pts := PackedVector3Array()
	for i in 220:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * radius * sqrt(rng.randf())
		if absf(p.dot(side)) > LANE + 1.1:
			pts.append(p + Vector3.UP * rng.randf_range(0.4, 1.5))
	_puffs = WoodLook.puffs(pts, 3.0, Color(0.62, 0.54, 0.5, 0.34))
	add_child(_puffs)
	var lane := PackedVector3Array()
	for i in 46:
		lane.append(lane_dir * lerpf(-radius, radius, float(i) / 45.0) + side * rng.randf_range(-LANE, LANE) * 0.8 + Vector3.UP * rng.randf_range(0.3, 1.6))
	_flies = WoodLook.fireflies(lane, 0.2, 0.4)
	add_child(_flies)
	WoodLook.show(_puffs, 0.0)
	WoodLook.show(_flies, 0.0)


## Whether `p` is in the smoke: inside the ring and out of the lane.
func covers(p: Vector3) -> bool:
	var d := p - global_position
	d.y = 0.0
	return d.length() < radius and absf(d.dot(lane_dir.cross(Vector3.UP))) > LANE


func is_thick() -> bool:
	return _t >= FADE and _t < _life


func clear() -> void:
	_life = minf(_life, _t)


func _physics_process(delta: float) -> void:
	_t += delta
	var k := minf(_t / FADE, 1.0) * (1.0 - smoothstep(_life, _life + FADE, _t))
	WoodLook.show(_puffs, k)
	WoodLook.show(_flies, k)
	if _t > _life + FADE:
		queue_free()
		return
	var hero := Hero.current(get_tree())
	if hero == null or not is_thick() or not covers(hero.global_position):
		_in = 0.0
		return
	_in += delta
	if _in >= GRACE:
		_in = GRACE - COUGH
		Audio.sfx_at("cough", hero.global_position)
		var info := HitInfo.new()
		info.source = "smoke"
		info.damage_q = 1
		info.damage = 0
		info.from_pos = hero.global_position
		info.unblockable = true
		hero.take_hit(info)
