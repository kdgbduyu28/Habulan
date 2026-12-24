class_name MirrorGate
extends RootTunnel
## A tall mirror (marker `mirror`: `to` the other mirror's id, `sign` 0..3, `facing`). Step into
## one, come out of its twin: the two share a colour and a sign. With links it stays clouded until
## everything linked to it is on.

const GLASS: Array[Color] = [Color("#7fe6ff"), Color("#ffc36b"), Color("#d59bff"), Color("#8dffa8")]

var sources: Array = []

var _glass: MeshInstance3D = null
var _clear := false
var _tone := Color.WHITE


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	var other := LayoutValidator.cell_of(l.marker(str(m.get("to", ""))))
	if other.x >= 0:
		exit_pos = l.world_pos(other.x, other.y, float(LevelBuilder.floor_height(l.cell_at(other.x, other.y))))
	rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
	add_to_group("interactable")
	add_to_group("mirror")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position.y = 0.7
	add_child(cs)
	var mark := posmod(int(m.get("sign", 0)), GLASS.size())
	_tone = GLASS[mark]
	var pen := MeshPen.new()
	var wood := Color("#6a4a3a")
	pen.box(Vector3(0, 0.1, -0.72), Vector3(1.6, 0.2, 0.5), wood.darkened(0.2))
	var rim: Array = []
	for k in 17:
		var a := -PI * 0.5 + TAU * float(k) / 16.0
		rim.append(Vector3(cos(a) * 0.72, 1.4 + sin(a) * 1.15, -0.72))
	pen.tube(rim, 0.11, 0.11, 6, Color("#d9a94e"))
	_sign(pen, mark, Vector3(0, 2.85, -0.72), _tone)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.3))
	add_child(mi)
	var gp := MeshPen.new()
	for k in 16:
		gp.flat_tri(Vector3(0, 1.4, -0.72), rim[k], rim[k + 1], Vector3.BACK, Color.WHITE)
	_glass = MeshInstance3D.new()
	_glass.mesh = gp.commit(Flood._flat(Color.WHITE, 1.0))
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glass)
	_show(true)


## The four signs: a moon ring, a cross of rays, a wave, a leaf.
static func _sign(pen: MeshPen, mark: int, at: Vector3, c: Color) -> void:
	match mark:
		0:
			for i in 8:
				var a := TAU * float(i) / 8.0
				pen.box(at + Vector3(cos(a), sin(a), 0) * 0.17, Vector3(0.12, 0.12, 0.1), c)
		1:
			for i in 4:
				pen.box(at, Vector3(0.52, 0.09, 0.1), c, Basis(Vector3.BACK, PI * float(i) / 4.0))
		2:
			for i in 5:
				pen.box(at + Vector3(-0.28 + 0.14 * float(i), 0.09 * (1.0 if i % 2 else -1.0), 0), Vector3(0.16, 0.12, 0.1), c)
		3:
			pen.box(at, Vector3(0.3, 0.3, 0.1), c, Basis(Vector3.BACK, PI * 0.25))
			pen.box(at + Vector3(0, -0.3, 0), Vector3(0.08, 0.24, 0.1), c)


func add_source(src: Node) -> void:
	if src != null and not sources.has(src):
		sources.append(src)
		_show(false)


func _show(on: bool) -> void:
	_clear = on
	_glass.material_override = Flood._flat(_tone.lightened(0.15) if on else Color("#56616b"), 0.78 if on else 0.95)


func _physics_process(_delta: float) -> void:
	if _clear:
		return
	for s in sources:
		if not (is_instance_valid(s) and bool(s.call("is_active"))):
			return
	_show(true)
	Audio.sfx_at("mirror", global_position, 1.0, 3.0)


func open_to_hero() -> bool:
	return _clear


func prompt() -> String:
	return "Step into the mirror" if _clear else "The glass is clouded"


func interact(hero: Hero) -> void:
	if _clear:
		Audio.sfx("mirror")
	super.interact(hero)
