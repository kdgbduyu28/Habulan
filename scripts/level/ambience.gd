class_name Ambience
extends Node3D
## The life of a place: fireflies and leaves drifting round the hero, birds that scatter when the
## hero comes close, eyes that watch from the trees, and the river's sound growing near water.
## No gameplay: nothing here collides, is targeted or is saved.

const MOTE: Shader = preload("res://assets/shaders/mote.gdshader")
const BIRD_NEAR := 6.5
const BIRD_FLIGHT := 4.0
const EYES_NEAR := 7.0
const EYES_FAR := 26.0
## Metres at which the river is at full volume, and at which it can no longer be heard.
const RIVER_NEAR := 3.0
const RIVER_FAR := 24.0

var hero: Node3D = null
var _around: Node3D
## [{node, wings, at, state: "rest" | "fly", t, dir}]
var _birds: Array = []
## [{node, phase}]
var _eyes: Array = []
var _water: PackedVector2Array = PackedVector2Array()
var _river_check := 0.0
var _t := 0.0


func setup(l: LevelLayout, mood: Dictionary, follow: Node3D) -> void:
	hero = follow
	_around = Node3D.new()
	_around.name = "AroundHero"
	add_child(_around)
	var low := Display.profile() == "low"
	var flies := int(mood.get("fireflies", 0))
	if flies > 0:
		_around.add_child(_particles("Fireflies", flies, Color(str(mood.get("motes", "#d8ff8a"))), 0.09, 0.35))
	var leaves := int(mood.get("leaves", 0))
	if leaves > 0:
		_around.add_child(_falling_leaves(leaves))
	if not low and (l.theme == "forest" or l.theme == "burrow"):
		_around.add_child(_puffs(Moods.color(mood, "fog").lightened(0.25)))
	if l.theme == "forest":
		_place_birds(l)
		_place_eyes(l, int(mood.get("eyes", 0)))
	for row in l.depth:
		for col in l.width:
			if str(l.cell_at(col, row).get("piece", "")) == "water":
				_water.append(Vector2(float(col) + 0.5, float(row) + 0.5) * l.cell)
	if hero != null:
		_around.position = hero.position


func bird_count() -> int:
	return _birds.size()


func eye_count() -> int:
	return _eyes.size()


## River loudness 0..1 at `at`.
func river_level(at: Vector3) -> float:
	var best := INF
	for w in _water:
		best = minf(best, w.distance_squared_to(Vector2(at.x, at.z)))
	return clampf(inverse_lerp(RIVER_FAR, RIVER_NEAR, sqrt(best)), 0.0, 1.0) if best < INF else 0.0


func _process(delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	_t += delta
	var at := hero.global_position
	_around.global_position = at
	_river_check -= delta
	if _river_check <= 0.0:
		_river_check = 0.25
		if not _water.is_empty():
			Audio.ambience_level("river", river_level(at))
	for b in _birds:
		_tick_bird(b, at, delta)
	for e in _eyes:
		var n: Node3D = e.node
		var d := n.global_position.distance_to(at)
		var blink := fposmod(_t + float(e.phase), 5.3) < 0.16
		n.visible = d > EYES_NEAR and d < EYES_FAR and not blink
		if n.visible:
			n.look_at(at + Vector3.UP * 1.2, Vector3.UP)


# --- particles ---------------------------------------------------------------------------------

static func _mote_mesh(hardness: float) -> QuadMesh:
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = MOTE
	m.set_shader_parameter("hardness", hardness)
	q.material = m
	return q


static func _fade(col: Color, peak: float) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color(col, 0.0), Color(col, peak), Color(col, peak * 0.3), Color(col, peak), Color(col, 0.0)])
	return g


static func _box(name_: String, amount: int, life: float, extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = name_
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _particles(name_: String, amount: int, col: Color, size: float, speed: float) -> CPUParticles3D:
	var p := _box(name_, amount, 6.0, Vector3(13, 1.3, 13))
	p.position.y = 1.5
	p.mesh = _mote_mesh(0.3)
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.5
	p.direction = Vector3(1, 0.3, 0.5)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.color_ramp = _fade(col, 1.0)
	return p


static func _falling_leaves(amount: int) -> CPUParticles3D:
	var p := _box("Leaves", amount, 7.0, Vector3(12, 1.0, 12))
	p.position.y = 6.0
	var pen := MeshPen.new()
	pen.leaf(Vector3.ZERO, 0.0, 0.2, 0.11, 0.03, 0.03, Color.WHITE, 1, 0.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	p.mesh = pen.commit(mat)
	p.direction = Vector3(1, -0.4, 0.4)
	p.spread = 30.0
	p.gravity = Vector3(0.05, -0.22, 0.03)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	p.angle_max = 360.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("#b8763c"), Color("#c8a04c")])
	p.color_initial_ramp = g
	return p


static func _puffs(col: Color) -> CPUParticles3D:
	var p := _box("Mist", 9, 11.0, Vector3(16, 0.3, 16))
	p.position.y = 0.5
	p.mesh = _mote_mesh(0.0)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 9.0
	p.direction = Vector3(1, 0, 0.4)
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 0.6, 1.0])
	g.colors = PackedColorArray([Color(col, 0.0), Color(col, 0.13), Color(col, 0.13), Color(col, 0.0)])
	p.color_ramp = g
	return p


# --- birds (maya) ------------------------------------------------------------------------------

## A few flocks beside the trail, each on a floor cell the hero will pass but not start on.
func _place_birds(l: LevelLayout) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(l.scatter_seed + 5)
	var bare := GroundCover.bare_cells(l)
	var start := LayoutValidator.cell_of(l.markers_of("start")[0]) if not l.markers_of("start").is_empty() else Vector2i.ZERO
	var taken: Array[Vector2i] = [start]
	for row in l.depth:
		for col in l.width:
			var c := l.cell_at(col, row)
			var here := Vector2i(col, row)
			if str(c.get("piece", "")) != "floor" or bool(c.get("path", false)) or bare.has(here):
				continue
			if not GroundCover._trail_near(l, col, row) or rng.randf() > 0.3:
				continue
			if taken.any(func(o: Vector2i) -> bool: return Vector2(o - here).length() < 9.0):
				continue
			taken.append(here)
			var spot := l.world_pos(float(col), float(row))
			for i in rng.randi_range(3, 5):
				_add_bird(spot + Vector3(rng.randf_range(-0.8, 0.8), 0.06, rng.randf_range(-0.8, 0.8)), rng)


func _add_bird(at: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = rng.randf() * TAU
	var brown := Color("#6a4a34")
	n.add_child(LevelBuilder.box_mesh(Vector3(0.09, 0.09, 0.17), Vector3(0, 0.08, 0), brown))
	n.add_child(LevelBuilder.box_mesh(Vector3(0.07, 0.07, 0.07), Vector3(0, 0.15, -0.09), Color("#4a3428")))
	var wings: Array = []
	for s: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * 0.04, 0.12, 0)
		hinge.add_child(LevelBuilder.box_mesh(Vector3(0.17, 0.015, 0.11), Vector3(s * 0.085, 0, 0), brown.lightened(0.12)))
		hinge.rotation.z = -s * 1.2
		n.add_child(hinge)
		wings.append([hinge, s])
	for m in n.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_birds.append({"node": n, "wings": wings, "state": "rest", "t": rng.randf() * 3.0, "dir": Vector3.ZERO})


func _tick_bird(b: Dictionary, at: Vector3, delta: float) -> void:
	if b.state == "gone":
		return
	var n: Node3D = b.node
	b.t = float(b.t) + delta
	if b.state == "rest":
		n.visible = n.global_position.distance_squared_to(at) < 900.0
		n.rotation.x = 0.5 if fposmod(float(b.t), 1.9) < 0.22 else 0.0  # pecking
		if n.global_position.distance_to(at) < BIRD_NEAR:
			b.state = "fly"
			b.t = 0.0
			var away := n.global_position - at
			away.y = 0.0
			away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
			b.dir = away.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(3.5, 5.0) + Vector3.UP * randf_range(3.0, 4.2)
			n.rotation = Vector3(0, atan2(-(b.dir as Vector3).x, -(b.dir as Vector3).z), 0)
			Audio.sfx("flutter", randf_range(1.5, 1.8))
		return
	n.position += (b.dir as Vector3) * delta
	for w in b.wings:
		(w[0] as Node3D).rotation.z = float(w[1]) * sin(float(b.t) * 34.0) * 0.9
	if float(b.t) > BIRD_FLIGHT:
		b.state = "gone"
		n.visible = false


# --- eyes in the trees -------------------------------------------------------------------------

func _place_eyes(l: LevelLayout, count: int) -> void:
	if count <= 0:
		return
	var spots: Array[Vector2i] = []
	for row in l.depth:
		for col in l.width:
			if str(l.cell_at(col, row).get("piece", "")) == "wall" and LevelBuilder.near_walkable(l, col, row, 1) \
					and not LevelBuilder.is_cliff(l, col, row):
				spots.append(Vector2i(col, row))
	if spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(l.scatter_seed + 9)
	var hf := LevelBuilder.forest_height_field(l)
	var col_ := Color("#ff8a4a") if l.mood == "blood_moon" else Color("#ffe27a")
	for i in count:
		var s := spots[rng.randi() % spots.size()]
		var n := Node3D.new()
		n.position = Vector3((float(s.x) + 0.5) * l.cell, LevelBuilder.wall_lift(l, hf, s.x, s.y) + rng.randf_range(1.0, 2.2),
				(float(s.y) + 0.5) * l.cell)
		for x: float in [-0.13, 0.13]:
			var eye := LevelBuilder.box_mesh(Vector3(0.1, 0.055, 0.03), Vector3(x, 0, 0), col_)
			eye.material_override = Toon.material(col_, false, col_)
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(eye)
		n.visible = false
		add_child(n)
		_eyes.append({"node": n, "phase": rng.randf() * 5.3})
