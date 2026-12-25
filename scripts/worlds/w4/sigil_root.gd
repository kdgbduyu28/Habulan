class_name SigilRoot
extends Node3D
## A sleeping root with a carved sigil (marker `sigil_root`: `to` [col, row]). With the Root Sigil
## the hero wakes it: it uncurls and carries them over, up or down, and back again from the far
## stone. Works in any world.

const ITEM := "root_sigil"
const SPEED := 7.5
const GLOW := Color("#a8f07a")

var marker_id := ""
var dest := Vector3.ZERO

var _here := Vector3.ZERO
var _root: MeshInstance3D = null
static var _mote: QuadMesh = null


## The carved stone at either end.
class Stone extends Area3D:
	var root: SigilRoot = null
	var far := false

	func prompt() -> String:
		return "Wake the root" if prompt_enabled() else "Needs the Root Sigil"

	func prompt_enabled() -> bool:
		return root != null and root.open_to_hero()

	func interact(hero: Hero) -> void:
		if root != null:
			root.carry(hero, not far)


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("sigil_root")
	var at := LayoutValidator.cell_of(m)
	var to := LayoutValidator.to_cell(m)
	_here = l.world_pos(at.x, at.y, float(LevelBuilder.floor_height(l.cell_at(at.x, at.y))))
	dest = l.world_pos(to.x, to.y, float(LevelBuilder.floor_height(l.cell_at(to.x, to.y)))) if to.x >= 0 else _here
	var way := dest - _here
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
	_stone(Vector3.ZERO, way, false)
	_stone(dest - _here, -way, true)
	_root = MeshInstance3D.new()
	_root.mesh = _arc_mesh(_here, dest)
	_root.visible = false
	add_child(_root)


func _stone(at: Vector3, way: Vector3, far: bool) -> void:
	var s := Stone.new()
	s.name = "Far" if far else "Near"
	s.root = self
	s.far = far
	s.position = at
	s.add_to_group("interactable")
	s.collision_layer = 32
	s.collision_mask = 0
	s.monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position.y = 0.6
	s.add_child(cs)
	var pen := MeshPen.new()
	var side := way.cross(Vector3.UP)
	for i in 8:
		var a := TAU * float(i) / 8.0
		pen.box(Vector3(cos(a) * 0.72, 0.05, sin(a) * 0.72), Vector3(0.5, 0.1, 0.34), Color("#77705f"), Basis(Vector3.UP, PI * 0.5 - a))
	# The sigil: a root with three branches, let into the ground.
	pen.box(way * 0.05 + Vector3(0, 0.07, 0), Vector3(0.1, 0.05, 0.95), GLOW, Basis(Vector3.UP, atan2(way.x, way.z)))
	for k: float in [-1.0, 1.0]:
		pen.box(way * 0.2 + side * 0.2 * k + Vector3(0, 0.07, 0), Vector3(0.09, 0.05, 0.5), GLOW, Basis(Vector3.UP, atan2(way.x, way.z) - 0.75 * k))
	# A curl of sleeping root on the side of the gap.
	var pts := []
	for i in 7:
		var a := float(i) * 0.85
		var r := 0.55 - 0.07 * float(i)
		pts.append(way * (0.95 - sin(a) * r * 0.6) + side * 0.85 + Vector3(0, 0.55 - cos(a) * r, 0))
	pen.tube(pts, 0.16, 0.05, 5, WoodLook.BARK_PALE)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.3))
	s.add_child(mi)
	s.add_child(_motes())
	add_child(s)


## Slow green sparks over the stone, so it shows above long grass and in the dark.
static func _motes() -> CPUParticles3D:
	if _mote == null:
		_mote = Ambience._mote_mesh(0.6)
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.amount = 6
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.7
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.32
	p.color_ramp = Ambience._fade(GLOW, 0.9)
	p.mesh = _mote
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 40.0
	p.position.y = 0.3
	return p


static func _arc(a: Vector3, b: Vector3, t: float) -> Vector3:
	var p := a.lerp(b, t)
	p.y = lerpf(a.y, b.y, smoothstep(0.0, 1.0, t)) + sin(PI * t) * (0.7 + 0.5 * absf(b.y - a.y))
	return p


static func _arc_mesh(a: Vector3, b: Vector3) -> ArrayMesh:
	var pen := MeshPen.new()
	for s in 3:
		var pts := []
		for i in 13:
			var t := float(i) / 12.0
			var w := t * 9.0 + TAU * float(s) / 3.0
			pts.append(_arc(a, b, t) - a + Vector3(cos(w) * 0.2, -0.32 + sin(w) * 0.16, sin(w) * 0.2))
		pen.tube(pts, 0.2, 0.13, 5, [WoodLook.BARK, WoodLook.BARK_PALE, WoodLook.BARK_DARK][s])
	return pen.commit(Flora.material(Color.WHITE, 0.15))


func open_to_hero() -> bool:
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	var s := level._save() if level != null else null
	return s != null and s.upgrades.has(ITEM)


func carry(hero: Hero, over: bool) -> void:
	if not open_to_hero():
		return
	var a := hero.global_position
	var b := (dest if over else _here) + Vector3.UP * 0.05
	var time := maxf(0.7, a.distance_to(b) / SPEED)
	if not hero.traversal.start_ride(func(t: float) -> Vector3: return _arc(a, b, t), time, b - Vector3.UP * 0.05):
		return
	Audio.sfx_at("root_grow", global_position, 1.2, 3.0)
	_root.visible = true
	_root.scale = Vector3(1.0, 0.3, 1.0)
	create_tween().tween_property(_root, "scale", Vector3.ONE, 0.25)
