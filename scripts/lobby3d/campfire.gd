class_name Campfire
extends Node3D
## The lobby's campfire: charred logs leaning together in a stone ring over a glowing ember bed,
## three animated toon flames (flame.gdshader), sparks and smoke, and an OmniLight3D that
## flickers ±FLICKER at random MIN_STEP–MAX_STEP s steps. Also builds the
## seats around it: the three heroes (their KayKit looks + HeroProps, sitting by a log) and
## the two NPCs (Ermitanyo sitting with his staff, Tao in his hat at his cart). Lobby figures
## keep animating while a dialogue pauses the tree (Figure.set_anim_always). Each seat carries an Area3D on
## PICK_LAYER whose meta "pick_id" names who it is, for the lobby's tap raycast.

const FLAME: Shader = preload("res://assets/shaders/flame.gdshader")
const LIGHT_ENERGY := 2.9
const LIGHT_COLOR := Color("#ffb066")
const LIGHT_RANGE := 11.0
const FLICKER := 0.15
const MIN_STEP := 0.08
const MAX_STEP := 0.2
## Physics layer 10: only the lobby's pick areas live there.
const PICK_LAYER := 1 << 9
const WOOD := Color("#70584a")
const STONE := Color("#6d6a66")
const ERMITANYO := Color("#7d6b4f")
const TAO := Color("#3c4a6b")
## [size (m), position, speed] of each flame, back to front.
const FLAMES := [
	[Vector2(0.95, 1.05), Vector3(-0.14, 0.12, -0.12), 0.85],
	[Vector2(0.8, 0.8), Vector3(0.2, 0.1, 0.0), 1.1],
	[Vector2(1.05, 1.3), Vector3(0.0, 0.1, 0.1), 1.0],
]

var light: OmniLight3D
var _flames: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _step_left := 0.0


func _ready() -> void:
	_rng.randomize()
	_build()


func _build() -> void:
	var low := Display.profile() == "low"
	var pit := MeshInstance3D.new()
	pit.name = "Pit"
	pit.mesh = _pit_mesh()
	# The light stands inside the pit, so its own logs would throw the shadows.
	pit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pit)
	var coals := MeshInstance3D.new()
	coals.name = "Embers"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.42
	cm.height = 0.12
	cm.radial_segments = 9
	coals.mesh = cm
	coals.material_override = Toon.material(Color("#d8431a"), false, Color("#c23a12"))
	coals.position.y = 0.07
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coals)
	for i in FLAMES.size():
		var f := MeshInstance3D.new()
		f.name = "Flame%d" % i
		var q := QuadMesh.new()
		q.size = FLAMES[i][0]
		q.center_offset = Vector3(0.0, q.size.y * 0.5, 0.0)  # grows from its foot
		f.mesh = q
		var m := ShaderMaterial.new()
		m.shader = FLAME
		m.set_shader_parameter("seed", float(i) * 1.7 + 0.4)
		m.set_shader_parameter("speed", FLAMES[i][2])
		m.render_priority = i
		f.material_override = m
		f.position = FLAMES[i][1]
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		_flames.append(f)
	add_child(_sparks(10 if low else 26))
	add_child(_smoke(6 if low else 14))
	light = OmniLight3D.new()
	light.name = "FireLight"
	light.light_color = LIGHT_COLOR
	light.light_energy = LIGHT_ENERGY
	light.omni_range = LIGHT_RANGE
	light.position = Vector3(0.0, 1.0, 0.0)
	add_child(light)


## The stone ring, ash and the logs leaning together: one vertex-coloured mesh.
static func _pit_mesh() -> ArrayMesh:
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 11:
		var a := TAU * (float(i) + rng.randf_range(-0.12, 0.12)) / 11.0
		var r := rng.randf_range(0.13, 0.19)
		pen.blob(Vector3(cos(a) * 0.7, r * 0.55, sin(a) * 0.7), Vector3(r * 1.15, r * 0.85, r), STONE.darkened(0.45),
				STONE.lightened(0.08) if i % 3 else STONE.darkened(0.12), rng, 0.14, 0.0, 6, 4)
	for i in 14:  # ash under the logs
		var a := TAU * float(i) / 14.0
		var b := TAU * float(i + 1) / 14.0
		pen.flat_tri(Vector3(0, 0.075, 0), Vector3(cos(a), 0.0, sin(a)) * 0.66 + Vector3.UP * 0.07,
				Vector3(cos(b), 0.0, sin(b)) * 0.66 + Vector3.UP * 0.07, Vector3.UP, Color("#2a2322"))
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.35 + rng.randf_range(-0.15, 0.15)
		var out := Vector3(cos(a), 0.0, sin(a))
		var foot := out * rng.randf_range(0.5, 0.6) + Vector3.UP * 0.1
		var tip := out * -0.05 + Vector3(0.0, rng.randf_range(0.36, 0.46), 0.0)
		log_pen(pen, foot, tip, 0.085, 0.06, WOOD if i % 2 else WOOD.darkened(0.2), Color("#b8a080"))
	return pen.commit(Flora.material(Color.WHITE))


## A round log from `a` to `b` with pale sawn ends and an inner ring.
static func log_pen(pen: MeshPen, a: Vector3, b: Vector3, r0: float, r1: float, bark: Color, cut: Color) -> void:
	pen.tube([a, b], r0, r1, 8, bark)
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var up := side.cross(axis)
	for e in [[a, -axis, r0], [b, axis, r1]]:
		for ring: Array in [[1.0, cut, 0.002], [0.55, cut.darkened(0.25), 0.006]]:
			var at: Vector3 = (e[0] as Vector3) + (e[1] as Vector3) * float(ring[2])
			var r := float(e[2]) * float(ring[0])
			for k in 8:
				var p := TAU * float(k) / 8.0
				var q := TAU * float(k + 1) / 8.0
				pen.flat_tri(at, at + (side * cos(p) + up * sin(p)) * r, at + (side * cos(q) + up * sin(q)) * r, e[1], ring[1])


static func _sparks(amount: int) -> CPUParticles3D:
	var p := Ambience._box("Sparks", amount, 2.4, Vector3(0.22, 0.05, 0.22))
	p.position.y = 0.5
	p.mesh = Ambience._mote_mesh(0.55)
	p.scale_amount_min = 0.025
	p.scale_amount_max = 0.06
	p.direction = Vector3.UP
	p.spread = 22.0
	p.gravity = Vector3(0.12, 0.25, 0.0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.5
	p.tangential_accel_min = -0.7
	p.tangential_accel_max = 0.7
	p.randomness = 0.6
	p.lifetime_randomness = 0.5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
	g.colors = PackedColorArray([Color("#fff0b0"), Color("#ffb347"), Color("#ff6a24"), Color(Color("#a02a10"), 0.0)])
	p.color_ramp = g
	return p


static func _smoke(amount: int) -> CPUParticles3D:
	var p := Ambience._box("Smoke", amount, 4.5, Vector3(0.12, 0.05, 0.12))
	p.position.y = 1.25
	p.mesh = Ambience._mote_mesh(0.0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	p.direction = Vector3.UP
	p.spread = 9.0
	p.gravity = Vector3(0.09, 0.04, 0.0)
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.75
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
	var col := Color("#8a6a72")
	g.colors = PackedColorArray([Color(Color("#c07048"), 0.0), Color(Color("#a87060"), 0.16), Color(col, 0.1), Color(col, 0.0)])
	p.color_ramp = g
	return p


func _process(delta: float) -> void:
	_step_left -= delta
	if _step_left > 0.0:
		return
	_step_left = _rng.randf_range(MIN_STEP, MAX_STEP)
	var k := _rng.randf_range(1.0 - FLICKER, 1.0 + FLICKER)
	if light != null:
		light.light_energy = LIGHT_ENERGY * k
	for f in _flames:
		f.scale = Vector3(1.0, lerpf(1.0, k, 0.5), 1.0)


# --- seats -------------------------------------------------------------------------------

## A hero seat: a log stool and the hero's Figure (its look + props), sitting. The Figure is
## the child named "Figure"; the lobby stands it up (idle / cheer) when selected. Without a
## model the placeholder sits by its scale instead.
static func make_hero_seat(id: String) -> Node3D:
	var seat := Node3D.new()
	seat.name = id
	var stool := MeshInstance3D.new()
	stool.name = "Log"
	stool.mesh = _seat_mesh()
	stool.position = Vector3(0.0, 0.0, 0.3)
	seat.add_child(stool)
	var fig := Figure.new()
	fig.name = "Figure"
	seat.add_child(fig)
	fig.setup_model(id, 1.1, Db.hex_color(str(Db.hero_def(id).get("color", "#c8372d"))))
	fig.set_anim_always(true)
	add_hero_props(fig, id)
	fig.play("sit")
	seat.add_child(_pick_area(id, 0.55, 1.1))
	return seat


static var _seat: ArrayMesh


## A fallen log to sit on, along X, with a broken-off branch.
static func _seat_mesh() -> ArrayMesh:
	if _seat == null:
		var pen := MeshPen.new()
		log_pen(pen, Vector3(-0.62, 0.17, 0.02), Vector3(0.6, 0.16, -0.02), 0.2, 0.18, WOOD.darkened(0.12), Color("#b8a080"))
		log_pen(pen, Vector3(0.3, 0.25, 0.05), Vector3(0.42, 0.42, 0.16), 0.06, 0.045, WOOD.darkened(0.12), Color("#b8a080"))
		_seat = pen.commit(Flora.material(Color.WHITE))
	return _seat


## The hero's signature props (HeroProps, shared with the hero kits).
static func add_hero_props(fig: Figure, id: String) -> Dictionary:
	return HeroProps.attach(fig, id)


## Ermitanyo: an old hermit sitting by the fire with a tall staff and a white beard.
static func make_ermitanyo() -> Node3D:
	var root := Node3D.new()
	root.name = "ermitanyo"
	var fig := Figure.new()
	fig.name = "Figure"
	root.add_child(fig)
	fig.setup_model("ermitanyo", 1.25, ERMITANYO)
	fig.set_anim_always(true)
	var sm := CylinderMesh.new()
	sm.top_radius = 0.035
	sm.bottom_radius = 0.045
	sm.height = 1.6
	var staff := MeshInstance3D.new()
	staff.name = "Staff"
	staff.mesh = sm
	staff.material_override = Toon.material(WOOD.darkened(0.2))
	var beard := MeshInstance3D.new()
	beard.name = "Beard"
	beard.mesh = _beard_mesh()
	if fig.is_model():
		# Model units (the slots carry the model's scale): along the hand's +Y, under the face.
		var k := Figure.MODEL_HEIGHT / 1.25
		sm.top_radius *= k
		sm.bottom_radius *= k
		sm.height *= k
		staff.position = Vector3(0.0, 0.6, 0.0)
		fig.slot("hand_r").add_child(staff)
		beard.position = Vector3(0.0, 0.2, 0.57)
		beard.scale = Vector3.ONE * k
		fig.slot("head").add_child(beard)
	else:
		staff.position = Vector3(0.42, 0.8, -0.1)
		fig.add_child(staff)
		beard.position = Vector3(0.0, 0.78, -0.24)
		beard.rotation.y = PI
		fig.add_child(beard)
	root.add_child(_pick_area("ermitanyo", 0.55, 1.3))
	return root


## A long white beard, looking toward +Z with the mouth at the origin: full at the jaw, tapering to a
## point, with a moustache over it.
static func _beard_mesh() -> ArrayMesh:
	var pen := MeshPen.new()
	var white := Color("#c9c2b4")
	var shade := Color("#8f8676")
	# [y, half width, how far it stands out]
	var rows := [[0.03, 0.16, 0.02], [-0.05, 0.17, 0.07], [-0.15, 0.14, 0.09], [-0.26, 0.085, 0.08], [-0.4, 0.0, 0.06]]
	var sides := 6
	var pts: Array = []
	for r in rows:
		var line: Array = []
		for k in sides + 1:
			var a := PI * float(k) / float(sides)
			# Every other column sits back a little: locks of hair.
			var out := float(r[2]) * sin(a) * (1.0 if k % 2 else 0.72)
			line.append(Vector3(-cos(a) * float(r[1]), float(r[0]) - (0.02 if k % 2 else 0.0), out))
		pts.append(line)
	for r in rows.size() - 1:
		for k in sides:
			var a := PI * (float(k) + 0.5) / float(sides)
			var n := Vector3(-cos(a), -0.15, sin(a) + 0.4).normalized()
			pen.quad(pts[r][k], pts[r][k + 1], pts[r + 1][k + 1], pts[r + 1][k], n, white if k % 2 else white.lerp(shade, 0.35))
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(0.0, 0.035, 0.07), Vector3(s * 0.08, 0.03, 0.075), Vector3(s * 0.17, -0.05, 0.04)], 0.032, 0.006, 5, white)
	return pen.commit(Flora.material(Color.WHITE))


## Tao's kariton: a two-wheeled vendor's cart under a scalloped red and cream awning, stacked with jars,
## sacks and charms. Wheels along X, counter toward -Z, 1.9 m wide.
static func _cart_mesh() -> ArrayMesh:
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var plank := Color("#7c6650")
	var dark := Color("#4c3f36")
	var red := Color("#96403c")
	var cream := Color("#ead9b4")
	var gold := Color("#d8a548")
	pen.box(Vector3(0, 0.62, 0), Vector3(1.8, 0.09, 0.95), dark)
	for s: float in [-1.0, 1.0]:  # plank sides
		for k in 3:
			pen.box(Vector3(0, 0.72 + 0.12 * k, s * 0.45), Vector3(1.8, 0.105, 0.05), plank.darkened(0.1 * float((k + int(s)) % 2)))
			pen.box(Vector3(s * 0.88, 0.72 + 0.12 * k, 0), Vector3(0.05, 0.105, 0.9), plank.darkened(0.08 * float(k % 2)))
	pen.box(Vector3(0, 1.06, -0.47), Vector3(1.95, 0.05, 0.22), gold.darkened(0.25))  # counter
	for x: float in [-0.86, 0.86]:
		for z: float in [-0.44, 0.44]:
			pen.tube([Vector3(x, 0.6, z), Vector3(x, 2.0 if z < 0.0 else 2.2, z)], 0.035, 0.03, 5, dark)
	# Awning: striped, sloping to the front, with a scalloped edge.
	var strips := 8
	for i in strips:
		var x0 := -1.08 + 2.16 * float(i) / float(strips)
		var x1 := -1.08 + 2.16 * float(i + 1) / float(strips)
		var col := red if i % 2 == 0 else cream
		pen.quad(Vector3(x0, 1.92, -0.78), Vector3(x1, 1.92, -0.78), Vector3(x1, 2.36, 0.0), Vector3(x0, 2.36, 0.0),
				Vector3(0, 0.9, -0.5).normalized(), col)
		pen.quad(Vector3(x0, 2.36, 0.0), Vector3(x1, 2.36, 0.0), Vector3(x1, 2.1, 0.62), Vector3(x0, 2.1, 0.62),
				Vector3(0, 0.9, 0.4).normalized(), col)
		for z: Array in [[-0.78, 1.92, -1.0], [0.62, 2.1, 1.0]]:
			var n := Vector3(0, 0, float(z[2]))
			var m := (x0 + x1) * 0.5
			var y := float(z[1])
			pen.quad(Vector3(x0, y, z[0]), Vector3(x1, y, z[0]), Vector3(x1, y - 0.12, z[0]), Vector3(x0, y - 0.12, z[0]), n, col)
			pen.flat_tri(Vector3(x0, y - 0.12, z[0]), Vector3(x1, y - 0.12, z[0]), Vector3(m, y - 0.22, z[0]), n, col)
	for s: float in [-1.0, 1.0]:  # spoked wheels, one at each end
		var hub := Vector3(s * 0.99, 0.45, 0)
		for k in 12:
			var a := TAU * float(k) / 12.0
			var b := TAU * float(k + 1) / 12.0
			pen.tube([hub + Vector3(0, cos(a), sin(a)) * 0.42, hub + Vector3(0, cos(b), sin(b)) * 0.42], 0.045, 0.045, 4, dark)
			if k % 2 == 0:
				pen.tube([hub, hub + Vector3(0, cos(a), sin(a)) * 0.42], 0.028, 0.028, 3, gold)
		pen.box(hub, Vector3(0.12, 0.13, 0.13), dark)
	# Wares on the counter.
	var jars := [Color("#4f9a8a"), Color("#a8705a"), Color("#7a5aa8"), Color("#d8a548"), Color("#5a86b8")]
	for i in 5:
		var at := Vector3(-0.72 + 0.27 * float(i), 1.08, -0.47)
		var r := rng.randf_range(0.075, 0.1)
		pen.blob(at + Vector3.UP * r, Vector3(r, r * 1.15, r), (jars[i] as Color).darkened(0.4), jars[i], rng, 0.0, 0.0, 7, 4)
		pen.tube([at + Vector3.UP * r * 1.9, at + Vector3.UP * (r * 1.9 + 0.06)], 0.04, 0.045, 6, cream)
	pen.blob(Vector3(-0.45, 1.12, 0.12), Vector3(0.34, 0.28, 0.27), Color("#6f5a3c"), Color("#b89a68"), rng, 0.08, 0.0, 7, 4)
	pen.blob(Vector3(0.28, 1.1, 0.14), Vector3(0.3, 0.24, 0.25), Color("#5a4636"), Color("#9a7a52"), rng, 0.08, 0.0, 7, 4)
	# Charms hanging from the front beam.
	for i in 4:
		var x := -0.66 + 0.3 * float(i)
		var drop := 1.62 - 0.07 * float(i % 2)
		pen.tube([Vector3(x, 1.92, -0.6), Vector3(x, drop, -0.6)], 0.008, 0.008, 3, cream)
		pen.box(Vector3(x, drop, -0.6), Vector3(0.09, 0.09, 0.03), gold if i % 2 else Color("#4f9a8a"), Basis(Vector3(0, 0, 1), PI / 4.0))
	# Beside it: a crate and a clay jar.
	pen.box(Vector3(-1.5, 0.24, -0.25), Vector3(0.52, 0.48, 0.48), plank, Basis(Vector3.UP, 0.35))
	pen.box(Vector3(-1.5, 0.49, -0.25), Vector3(0.57, 0.05, 0.53), dark, Basis(Vector3.UP, 0.35))
	pen.blob(Vector3(-1.45, 0.66, -0.25), Vector3(0.15, 0.17, 0.15), Color("#6a4a3c"), Color("#a06a50"), rng, 0.0, 0.0, 8, 4)
	return pen.commit(Flora.material(Color.WHITE))


## Misteryosong Tao: in his dark hat, sitting in front of his cart at the edge of the clearing.
static func make_tao() -> Node3D:
	var root := Node3D.new()
	root.name = "tao"
	var cart := Node3D.new()
	cart.name = "Cart"
	cart.position = Vector3(0.35, 0.0, 1.35)
	var body := MeshInstance3D.new()
	body.name = "Model"
	body.mesh = _cart_mesh()
	cart.add_child(body)
	var lamp := LevelBuilder.box_mesh(Vector3(0.16, 0.2, 0.16), Vector3(0.74, 1.56, -0.62), LevelBuilder.LANTERN_FLAME)
	lamp.name = "Lamp"
	lamp.material_override = Toon.material(LevelBuilder.LANTERN_FLAME, true, LevelBuilder.LANTERN_FLAME)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cart.add_child(lamp)
	var glow := OmniLight3D.new()
	glow.light_color = LevelBuilder.LANTERN_FLAME
	glow.omni_range = 3.6
	glow.light_energy = 1.3
	glow.position = Vector3(0.6, 1.5, -1.0)
	cart.add_child(glow)
	root.add_child(cart)
	var fig := Figure.new()
	fig.name = "Figure"
	root.add_child(fig)
	fig.setup_model("tao", 1.1, TAO)
	fig.set_anim_always(true)
	if fig.is_model():
		fig.play("sit")
	else:
		fig.scale = Vector3(1.0, 0.75, 1.0)  # sitting
		var hood := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.0
		hm.bottom_radius = 0.34
		hm.height = 0.5
		hood.mesh = hm
		hood.position = Vector3(0.0, 0.7 + Figure.HEAD_RADIUS + 0.1, 0.03)
		hood.material_override = Toon.material(TAO.darkened(0.25))
		fig.add_child(hood)
	root.add_child(_pick_area("tao", 0.6, 1.0))
	return root


static func _pick_area(id: String, radius: float, height: float) -> Area3D:
	var area := Area3D.new()
	area.name = "Pick"
	area.collision_layer = PICK_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("pick_id", id)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0)
	cs.shape = cap
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	area.add_child(cs)
	return area
