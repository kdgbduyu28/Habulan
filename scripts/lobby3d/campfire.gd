class_name Campfire
extends Node3D
## The lobby's campfire: stacked logs in a stone ring, a flame of emissive cones, and an
## OmniLight3D that flickers ±FLICKER at random MIN_STEP–MAX_STEP s steps. Also builds the
## seats around it: the three heroes (Figure + their kit props, sitting on a log stool) and the
## two NPCs (Ermitanyo with his staff, Tao hooded at his cart). Each seat carries an Area3D on
## PICK_LAYER whose meta "pick_id" names who it is, for the lobby's tap raycast.

const LIGHT_ENERGY := 2.2
const LIGHT_COLOR := Color("#ffb060")
const FLICKER := 0.15
const MIN_STEP := 0.08
const MAX_STEP := 0.2
## Physics layer 10: only the lobby's pick areas live there.
const PICK_LAYER := 1 << 9
const WOOD := Color("#7a5230")
const STONE := Color("#6d6a66")
const ERMITANYO := Color("#7d6b4f")
const TAO := Color("#3c4a6b")

var light: OmniLight3D
var _flames: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _step_left := 0.0


func _ready() -> void:
	_rng.randomize()
	_build()


func _build() -> void:
	for i in 8:
		var a := TAU * float(i) / 8.0
		var stone := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.22
		stone.mesh = sm
		stone.material_override = Toon.material(STONE)
		stone.position = Vector3(cos(a) * 0.62, 0.08, sin(a) * 0.62)
		add_child(stone)
	# Two crossed layers of logs.
	for layer in 2:
		for side: float in [-1.0, 1.0]:
			var log_mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = 0.08
			cm.height = 0.9
			log_mi.mesh = cm
			log_mi.material_override = Toon.material(WOOD)
			log_mi.rotation_degrees = Vector3(90.0, 90.0 * layer, 0.0)
			var off := 0.18 * side
			log_mi.position = Vector3(off if layer == 0 else 0.0, 0.08 + 0.15 * layer, 0.0 if layer == 0 else off)
			add_child(log_mi)
	var flame_cols: Array[Color] = [Color("#ff7a1a"), Color("#ffb83a"), Color("#ffe07a")]
	for i in 3:
		var f := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.32 - 0.08 * i
		cone.height = 0.9 - 0.18 * i
		f.mesh = cone
		f.material_override = Toon.material(flame_cols[i], false, flame_cols[i])
		f.position = Vector3(0.0, 0.3 + cone.height * 0.5, 0.0)
		f.name = "Flame%d" % i
		add_child(f)
		_flames.append(f)
	light = OmniLight3D.new()
	light.name = "FireLight"
	light.light_color = LIGHT_COLOR
	light.light_energy = LIGHT_ENERGY
	light.omni_range = 9.0
	light.position = Vector3(0.0, 0.9, 0.0)
	add_child(light)


func _process(delta: float) -> void:
	_step_left -= delta
	if _step_left > 0.0:
		return
	_step_left = _rng.randf_range(MIN_STEP, MAX_STEP)
	var k := _rng.randf_range(1.0 - FLICKER, 1.0 + FLICKER)
	if light != null:
		light.light_energy = LIGHT_ENERGY * k
	for f in _flames:
		f.scale = Vector3(1.0, k, 1.0)


# --- seats -------------------------------------------------------------------------------

## A hero seat: a log stool and the hero's Figure (colour + kit props), sitting. The Figure is
## the child named "Figure"; the lobby tweens its scale to stand it up.
static func make_hero_seat(id: String) -> Node3D:
	var seat := Node3D.new()
	seat.name = id
	var stool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.3
	cm.height = 0.3
	stool.mesh = cm
	stool.material_override = Toon.material(WOOD)
	stool.position = Vector3(0.0, 0.15, 0.25)
	seat.add_child(stool)
	var fig := Figure.new()
	fig.name = "Figure"
	seat.add_child(fig)
	fig.setup(Db.hex_color(str(Db.hero_def(id).get("color", "#c8372d"))), 1.1)
	add_hero_props(fig, id)
	seat.add_child(_pick_area(id, 0.55, 1.1))
	return seat


## The kit props, simplified from the hero kits: Totoy's stick and lid, Nene's slingshot and
## pouch, Teks's card fan, cape and cap brim.
static func add_hero_props(fig: Figure, id: String) -> void:
	match id:
		"totoy":
			var stick := LevelBuilder.box_mesh(Vector3(0.06, 0.06, 0.8), Vector3(0.38, 0.55, -0.4), WOOD)
			fig.add_child(stick)
			var lid := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.28
			lm.bottom_radius = 0.28
			lm.height = 0.05
			lid.mesh = lm
			lid.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			lid.position = Vector3(-0.38, 0.5, -0.1)
			lid.material_override = Toon.material(Color("#9aa3ab"))
			fig.add_child(lid)
		"nene":
			var sling := Node3D.new()
			sling.position = Vector3(0.36, 0.45, -0.15)
			sling.add_child(LevelBuilder.box_mesh(Vector3(0.04, 0.22, 0.04), Vector3.ZERO, WOOD))
			for side: float in [-1.0, 1.0]:
				var prong := LevelBuilder.box_mesh(Vector3(0.035, 0.16, 0.035), Vector3(0.04 * side, 0.16, 0.0), WOOD)
				prong.rotation = Vector3(0.0, 0.0, deg_to_rad(-25.0 * side))
				sling.add_child(prong)
			fig.add_child(sling)
			fig.add_child(LevelBuilder.box_mesh(Vector3(0.14, 0.14, 0.1), Vector3(-0.27, 0.22, 0.02), Color("#b03030")))
		"teks":
			var fan := Node3D.new()
			fan.position = Vector3(0.38, 0.5, -0.18)
			for i in 3:
				var card := LevelBuilder.box_mesh(Vector3(0.11, 0.16, 0.012), Vector3(0.03 * (i - 1), 0.04, 0.0), Color("#f2efe6"))
				card.rotation = Vector3(0.0, 0.0, deg_to_rad(-20.0 * (i - 1)))
				fan.add_child(card)
			fig.add_child(fan)
			fig.add_child(LevelBuilder.box_mesh(Vector3(0.46, 0.62, 0.04), Vector3(0.0, 0.42, 0.28), Color("#6b3fa0").darkened(0.2)))
			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.3
			bm.bottom_radius = 0.3
			bm.height = 0.03
			brim.mesh = bm
			brim.position = Vector3(0.0, 0.7 + Figure.HEAD_RADIUS - 0.08 + 0.14, -0.06)
			brim.material_override = Toon.material(Color("#c8372d"))
			fig.add_child(brim)


## Ermitanyo: an old hermit standing by the fire with a tall staff.
static func make_ermitanyo() -> Node3D:
	var root := Node3D.new()
	root.name = "ermitanyo"
	var fig := Figure.new()
	fig.name = "Figure"
	root.add_child(fig)
	fig.setup(ERMITANYO, 1.25)
	var staff := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.035
	sm.bottom_radius = 0.045
	sm.height = 1.6
	staff.mesh = sm
	staff.material_override = Toon.material(WOOD.darkened(0.2))
	staff.position = Vector3(0.42, 0.8, -0.1)
	fig.add_child(staff)
	var beard := LevelBuilder.box_mesh(Vector3(0.22, 0.2, 0.08), Vector3(0.0, 0.78, -0.27), Color("#e8e2d4"))
	fig.add_child(beard)
	root.add_child(_pick_area("ermitanyo", 0.55, 1.3))
	return root


## Misteryosong Tao: hooded, sitting at his cart at the edge of the clearing.
static func make_tao() -> Node3D:
	var root := Node3D.new()
	root.name = "tao"
	var cart := LevelBuilder.box_mesh(Vector3(1.3, 0.6, 0.8), Vector3(0.9, 0.55, 0.0), WOOD)
	root.add_child(cart)
	for side: float in [-1.0, 1.0]:
		var wheel := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.3
		wm.bottom_radius = 0.3
		wm.height = 0.08
		wheel.mesh = wm
		wheel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		wheel.position = Vector3(0.9 + 0.45 * side, 0.3, 0.44)
		wheel.material_override = Toon.material(WOOD.darkened(0.35))
		root.add_child(wheel)
	var canopy := LevelBuilder.box_mesh(Vector3(1.4, 0.06, 0.9), Vector3(0.9, 1.6, 0.0), Color("#8a3b3b"))
	root.add_child(canopy)
	var fig := Figure.new()
	fig.name = "Figure"
	root.add_child(fig)
	fig.setup(TAO, 1.1)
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
