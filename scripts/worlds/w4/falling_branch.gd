class_name FallingBranch
extends Node3D
## A branch the Kapre shakes loose over the hero. Its shadow follows them, then stops; HOLD seconds
## later it lands there. Totoy can turn it with a timed block.

const FOLLOW := 0.85
const HOLD := 0.5
const RADIUS := 1.5
const DROP := 9.0

var damage_q := 4
var attacker: Object = null

var _t := 0.0
var _landed := false
var _limb: MeshInstance3D = null
var _shadow: MeshInstance3D = null


func _ready() -> void:
	add_to_group("falling_branch")
	var pen := MeshPen.new()
	pen.tube([Vector3(-1.5, 0.2, 0), Vector3(0, 0.32, 0.1), Vector3(1.6, 0.2, -0.1)], 0.3, 0.16, 7, WoodLook.BARK)
	for i in 5:
		var x := -1.0 + 0.5 * float(i)
		var s := 1.0 if i % 2 else -1.0
		pen.tube([Vector3(x, 0.3, 0), Vector3(x + 0.3, 0.6, 0.7 * s)], 0.09, 0.03, 4, WoodLook.BARK_DARK)
		for k in 3:
			pen.leaf(Vector3(x + 0.3, 0.6, 0.7 * s), TAU * float(k) / 3.0, 0.6, 0.26, 0.15, 0.15, WoodLook.HIGH, 1, 0.7)
	_limb = MeshInstance3D.new()
	_limb.mesh = pen.commit(Flora.material(Color.WHITE, 0.1))
	_limb.visible = false
	add_child(_limb)
	_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS
	disc.height = 0.02
	disc.radial_segments = 24
	_shadow.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.5, 0.06, 0.02, 0.5)
	_shadow.material_override = mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position.y = 0.07
	add_child(_shadow)


func has_landed() -> bool:
	return _landed


func _physics_process(delta: float) -> void:
	_t += delta
	var hero := Hero.current(get_tree())
	if _t < FOLLOW:
		if hero != null:
			global_position = global_position.lerp(Vector3(hero.global_position.x, global_position.y, hero.global_position.z), minf(1.0, delta * 9.0))
		_shadow.scale = Vector3.ONE * (0.4 + 0.6 * _t / FOLLOW)
		return
	var k := (_t - FOLLOW) / HOLD
	if k < 1.0:
		_limb.visible = true
		_limb.position.y = DROP * (1.0 - k * k)
		return
	if not _landed:
		_land(hero)
	if _t > FOLLOW + HOLD + 1.0:
		queue_free()
	elif _t > FOLLOW + HOLD + 0.6:
		_limb.scale = Vector3(1.0, maxf(0.02, _limb.scale.y - delta * 3.0), 1.0)


func _land(hero: Hero) -> void:
	_landed = true
	_limb.position.y = 0.0
	_shadow.visible = false
	Audio.sfx_at("slam", global_position, 1.2)
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.dust(global_position, 10, 1.6)
	if hero == null:
		return
	var d := hero.global_position - global_position
	if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() < RADIUS:
		var info := HitInfo.new()
		info.source = "branch"
		info.damage_q = damage_q
		info.damage = 0
		var from := attacker as Node3D if attacker != null and is_instance_valid(attacker) else null
		info.from_pos = from.global_position if from != null else global_position  # it is his blow: face him to block it
		info.team = "enemy"
		info.attacker = attacker if is_instance_valid(attacker) else null
		hero.take_hit(info)
