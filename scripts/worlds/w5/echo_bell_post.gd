class_name EchoBellPost
extends Area3D
## A bronze bell on a post (marker `echo_bell`: `group`, `order` 1..n). The bells of one group must
## ring in order. While they wait and the hero is near, they show the order themselves: each glows
## and sends out a ring of light in turn, a spark runs on to the next, and its base has that many
## notches cut in it. A wrong bell only quiets the others.

const NEAR := 15.0
const STEP := 0.75
const REST := 3.6
const DIM := Color("#c98a3a")
const LIT := Color("#8ff2ff")

var marker_id := ""
var group := ""
var order := 1

var _lit := false
var _done := false
var _bell: Node3D = null
var _bronze: MeshInstance3D = null
var _ring: MeshInstance3D = null
var _spark: MeshInstance3D = null
var _tune_t := 0.0
var _tune_i := 0


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	group = str(m.get("group", "bells"))
	order = maxi(1, int(m.get("order", 1)))
	add_to_group("interactable")
	add_to_group("echo_bell")
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position.y = 0.7
	add_child(cs)
	add_child(LevelBuilder.make_hurtbox(self, Vector3(1.0, 2.0, 1.0), Vector3(0, 1.1, 0)))
	var wood := Color("#5a4636")
	var pen := MeshPen.new()
	pen.box(Vector3(0, 0.14, 0), Vector3(1.3, 0.28, 0.9), Color("#74858f"))
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.55, 1.1, 0), Vector3(0.14, 1.9, 0.14), wood)
	pen.box(Vector3(0, 2.05, 0), Vector3(1.5, 0.16, 0.2), wood.lightened(0.1))
	for i in order:  # one notch for its place in the order, front and back
		var x := (float(i) - float(order - 1) * 0.5) * 0.24
		for z: float in [-0.46, 0.46]:
			pen.box(Vector3(x, 0.15, z), Vector3(0.11, 0.17, 0.04), LIT)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.3))
	add_child(mi)
	_bell = Node3D.new()
	_bell.position.y = 1.95
	add_child(_bell)
	var bp := MeshPen.new()
	bp.tube([Vector3(0, -0.08, 0), Vector3(0, -0.2, 0), Vector3(0, -0.55, 0)], 0.16, 0.34, 12, Color.WHITE)
	bp.tube([Vector3(0, -0.55, 0), Vector3(0, -0.68, 0)], 0.34, 0.44, 12, Color.WHITE)
	bp.blob(Vector3(0, -0.72, 0), Vector3.ONE * 0.1, Color.WHITE, Color.WHITE, RandomNumberGenerator.new(), 0.0, 0.0, 8, 5)
	_bronze = MeshInstance3D.new()
	_bronze.mesh = bp.commit(Flora.material(Color.WHITE))
	_bell.add_child(_bronze)
	_ring = _glow_mesh(_torus(), LIT)
	_ring.position.y = 0.32
	add_child(_ring)
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	_spark = _glow_mesh(sm, LIT)
	_spark.top_level = true
	add_child(_spark)
	_paint(DIM)


static func _torus() -> TorusMesh:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 28
	tm.ring_segments = 4
	return tm


static func _glow_mesh(mesh: Mesh, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(c, false, c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


func _paint(c: Color) -> void:
	_bronze.material_override = Toon.material(c, false, c * (0.75 if c == LIT else 0.12))


func is_active() -> bool:
	return _lit


func prompt() -> String:
	return "It has rung" if _lit else "Ring the bell"


func prompt_enabled() -> bool:
	return not _lit


func interact(_hero: Hero) -> void:
	ring()


func take_hit(info: HitInfo) -> void:
	if info != null and info.team == "hero":
		ring()


## The bells of this group, in order.
func peers() -> Array[EchoBellPost]:
	var out: Array[EchoBellPost] = []
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("echo_bell"):
			if n is EchoBellPost and (n as EchoBellPost).group == group:
				out.append(n)
	out.sort_custom(func(a: EchoBellPost, b: EchoBellPost) -> bool: return a.order < b.order)
	return out


func ring() -> void:
	if _lit:
		return
	var all := peers()
	var rung := all.filter(func(b: EchoBellPost) -> bool: return b._lit).size()
	pulse(1.0)
	if order != rung + 1:
		Audio.sfx_at("bell_dull", global_position)
		for b in all:
			b._hush()
		return
	_lit = true
	_paint(LIT)
	for b in all:
		b._tune_t = -1.5  # let the hero go on before showing it again
	if rung + 1 == all.size():
		for b in all:
			b._done = true
			b.pulse(2.2)
		Audio.sfx("quest_done")


func _hush() -> void:
	_tune_t = -1.0
	_tune_i = 0
	if _lit:
		_lit = false
		_paint(DIM)


## A ring of light out over the floor, and the bell's own note (higher along the order).
func pulse(size := 1.0) -> void:
	Audio.sfx_at("echo_bell", global_position, 0.85 + 0.14 * float(order), 2.0 if size >= 1.0 else -6.0)
	_ring.visible = true
	_ring.scale = Vector3(0.4, 1.0, 0.4)
	if not is_inside_tree():
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ring, "scale", Vector3(2.4 * size, 1.0, 2.4 * size), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_bell, "rotation:x", 0.0, 0.7).from(0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void: _ring.visible = false)


## A spark that runs from this bell to `next`.
func _send(next: EchoBellPost) -> void:
	var a := global_position + Vector3.UP * 1.6
	var b := next.global_position + Vector3.UP * 1.6
	_spark.visible = true
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _spark.global_position = a.lerp(b, t) + Vector3.UP * sin(t * PI) * 0.8, 0.0, 1.0, STEP)
	tw.tween_callback(func() -> void: _spark.visible = false)


## The first bell leads the showing.
func _physics_process(delta: float) -> void:
	if _done or order != 1:
		return
	var hero := Hero.current(get_tree())
	var all := peers()
	if hero == null or not all.any(func(b: EchoBellPost) -> bool: return b.global_position.distance_to(hero.global_position) < NEAR):
		_tune_t = 0.0
		_tune_i = 0
		return
	_tune_t += delta
	if _tune_i < all.size():
		if _tune_t >= STEP:
			_tune_t = 0.0
			all[_tune_i].pulse(0.7)
			if _tune_i + 1 < all.size():
				all[_tune_i]._send(all[_tune_i + 1])
			_tune_i += 1
	elif _tune_t >= REST:
		_tune_t = 0.0
		_tune_i = 0
