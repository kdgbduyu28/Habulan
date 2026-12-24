class_name GroundPatch
extends Node3D
## A patch of ground that hurts for a while: "thorns" (left by the thorn crawler) or "embers" (where
## a fire orb landed). It grows or glows for WARN seconds before it can hurt, and never lasts.

const WARN := 0.6
const REACH := 0.75
const REST := 1.0

static var _meshes: Dictionary = {}

var kind := "thorns"
var life := 5.0
var damage_q := 1

var _t := 0.0
var _rest := 0.0
var _mesh: MeshInstance3D = null


static func spawn(holder: Node, at: Vector3, p_kind: String, p_life: float) -> GroundPatch:
	var p := GroundPatch.new()
	p.kind = p_kind
	p.life = p_life
	holder.add_child(p)
	p.global_position = at
	return p


func _ready() -> void:
	add_to_group("ground_patch")
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _build(kind)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.scale = Vector3(1.0, 0.15, 1.0)
	add_child(_mesh)


static func _build(p_kind: String) -> ArrayMesh:
	if _meshes.has(p_kind):
		return _meshes[p_kind]
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p_kind)
	for i in 11:
		var a := TAU * float(i) / 11.0
		var d := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.12, 0.7)
		if p_kind == "embers":
			var h := rng.randf_range(0.25, 0.55)
			pen.tube([d, d + Vector3(0.03, h * 0.5, 0), d + Vector3(0, h, 0.02)], 0.13, 0.01, 4, Color("#ff7a2a") if i % 3 else Color("#ffe08a"), 0.0, 1.0)
		else:
			var tip := d * 1.1 + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.3, 0.6), rng.randf_range(-0.1, 0.1))
			pen.tube([d, tip], 0.07, 0.005, 4, Color("#8a4a56") if i % 2 else Color("#e8c8a0"))
	_meshes[p_kind] = pen.commit(Flora.material(Color.WHITE, 0.9 if p_kind == "embers" else 0.12))
	return _meshes[p_kind]


func armed() -> bool:
	return _t >= WARN and _t < life


## Ends it early (its maker died, or the arena is put in order).
func wither() -> void:
	life = minf(life, _t)


func _physics_process(delta: float) -> void:
	_t += delta
	_rest = maxf(0.0, _rest - delta)
	var up := smoothstep(0.0, WARN, _t) * 0.85 + 0.15
	var out := 1.0 - smoothstep(life, life + 0.4, _t)
	_mesh.scale = Vector3(1.0, maxf(0.02, up * out), 1.0)
	if _t > life + 0.4:
		queue_free()
		return
	var hero := Hero.current(get_tree())
	if hero == null or _rest > 0.0 or not armed():
		return
	var d := hero.global_position - global_position
	if absf(d.y) < 0.5 and Vector2(d.x, d.z).length() < REACH:
		_rest = REST
		var info := HitInfo.new()
		info.damage_q = damage_q
		info.damage = 0
		info.from_pos = global_position
		info.unblockable = true
		hero.take_hit(info)
