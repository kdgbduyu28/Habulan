class_name RootKnot
extends Node3D
## One of the knots that feed the Kapre in his second and third phases. HITS blows break it, a heavy
## blow counts twice, a pebble breaks it at once.

signal broken

const HITS := 3
const GLOW := Color("#ffb23a")

static var _mesh: ArrayMesh = null

var _left := HITS
var _t := 0.0
var _root: Node3D = null
var _heart: MeshInstance3D = null


func _ready() -> void:
	add_to_group("root_knot")
	if _mesh == null:
		var pen := MeshPen.new()
		for i in 6:
			var a := TAU * float(i) / 6.0
			var d := Vector3(cos(a), 0, sin(a))
			pen.tube([d * 1.15 - Vector3.UP * 0.1, d * 0.7 + Vector3.UP * 0.35, d.rotated(Vector3.UP, 0.7) * 0.42 + Vector3.UP * 1.0, d.rotated(Vector3.UP, 1.5) * 0.14 + Vector3.UP * 1.55],
					0.17, 0.06, 5, WoodLook.BARK_PALE if i % 2 else WoodLook.BARK)
		_mesh = pen.commit(Flora.material(Color.WHITE, 0.15))
	_root = Node3D.new()
	add_child(_root)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	_root.add_child(mi)
	_heart = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.7
	sm.radial_segments = 10
	sm.rings = 6
	_heart.mesh = sm
	_heart.position.y = 0.72
	_heart.material_override = Toon.material(GLOW, false, GLOW)
	_root.add_child(_heart)
	add_child(LevelBuilder.make_hurtbox(self, Vector3(1.5, 1.7, 1.5), Vector3(0, 0.85, 0)))
	_root.scale = Vector3(1.0, 0.05, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_root.scale.y = lerpf(_root.scale.y, 1.0, minf(1.0, delta * 5.0))
	_heart.scale = Vector3.ONE * (1.0 + 0.14 * sin(_t * 5.0))


func is_broken() -> bool:
	return _left <= 0


func take_hit(info: HitInfo) -> void:
	if is_broken() or info == null or info.element == "gust":
		return
	_left = 0 if info.source == "shot" else _left - (2 if info.heavy else 1)
	Audio.sfx_at("twig", global_position, 0.7, 4.0)
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv != null:
		lv.sparks(global_position + Vector3.UP * 0.8, GLOW)
	if _left <= 0:
		_left = 0
		if lv != null:
			lv.dust(global_position + Vector3.UP * 0.5, 10, 1.2)
		broken.emit()
		queue_free()
