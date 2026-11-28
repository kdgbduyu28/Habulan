class_name HeroProps
extends RefCounted
## The heroes' signature props, built in code and attached to a Figure's slots: Totoy's arnis
## stick (right hand), trash-can lid (left hand), spiky black hair and red headband (head),
## Nene's slingshot (right hand), pouch (hip, on the chest slot) and black ponytail (head),
## Teks's TEKS cap (head) and card fan (right hand). Teks's purple cape
## is the Mage cape tinted by his look. Shared by the hero kits and the lobby.
##
## Sizes are KayKit model units: a slot inherits the model's scale (height / 2.19), and a hand
## slot holds things along its +Y, as the KayKit weapons do. A placeholder Figure gets anchor
## nodes at its hands, head and chest with the same scale, so the same props fit it.

const WOOD := Color("#7a5230")
const LID := Color("#9aa3ab")
const POUCH := Color("#b03030")
const CAP := Color("#c8372d")
const CARD := Color("#f2efe6")
const HAIR := Color("#1a1a1a")
const RED := Color("#c8372d")
## Placeholder anchors (Figure space, metres) for figures without a model.
const ANCHORS := {
	"hand_r": Vector3(0.38, 0.5, -0.1), "hand_l": Vector3(-0.38, 0.5, -0.1),
	"head": Vector3(0.0, 0.62, 0.0), "chest": Vector3(0.0, 0.49, 0.0),
}


## Builds hero `id`'s props on `fig` and returns them by name: totoy {stick, lid, hair,
## headband}, nene {slingshot, pouch, ponytail}, teks {cap, cards}. Unknown ids get nothing. Calling it again replaces
## the props instead of doubling them.
static func attach(fig: Figure, id: String) -> Dictionary:
	var out := {}
	if fig == null:
		return out
	match id:
		"totoy":
			out["stick"] = _put(fig, "hand_r", _stick())
			out["lid"] = _put(fig, "hand_l", _lid())
			out["hair"] = _put(fig, "head", _spiky_hair())
			out["headband"] = _put(fig, "head", _headband())
		"nene":
			out["slingshot"] = _put(fig, "hand_r", _slingshot())
			out["pouch"] = _put(fig, "chest", _pouch())
			out["ponytail"] = _put(fig, "head", _ponytail())
		"teks":
			out["cap"] = _put(fig, "head", _cap())
			out["cards"] = _put(fig, "hand_r", _cards())
	return out


## Adds `prop` under the figure's slot (or placeholder anchor), replacing one of the same name.
static func _put(fig: Figure, slot_name: String, prop: Node3D) -> Node3D:
	var parent := _anchor(fig, slot_name)
	var old := parent.get_node_or_null(NodePath(str(prop.name)))
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	parent.add_child(prop)
	return prop


static func _anchor(fig: Figure, slot_name: String) -> Node3D:
	if fig.is_model():
		return fig.slot(slot_name)
	var anchor_name := "Anchor_" + slot_name
	var a := fig.get_node_or_null(NodePath(anchor_name)) as Node3D
	if a == null:
		a = Node3D.new()
		a.name = anchor_name
		a.position = ANCHORS.get(slot_name, Vector3.ZERO)
		a.rotation.y = PI  # model space faces +Z
		a.scale = Vector3.ONE * (Figure.BASE_HEIGHT / Figure.MODEL_HEIGHT)
		fig.add_child(a)
	return a


static func _mesh(mesh: Mesh, color: Color, at: Vector3, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(color)
	mi.position = at
	mi.rotation_degrees = rot_deg
	return mi


static func _box(size: Vector3, at: Vector3, color: Color, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mesh(bm, color, at, rot_deg)


## Arnis stick: a thin rattan rod held like a KayKit one-handed weapon.
static func _stick() -> Node3D:
	var root := Node3D.new()
	root.name = "Stick"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.055
	cm.height = 1.3
	root.add_child(_mesh(cm, WOOD, Vector3(0.0, 0.45, 0.0)))
	return root


## Trash-can lid: a grey disc facing out of the left hand like the KayKit round shield, with a
## raised rim and a centre knob.
static func _lid() -> Node3D:
	var root := Node3D.new()
	root.name = "Lid"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.45
	disc.bottom_radius = 0.45
	disc.height = 0.06
	root.add_child(_mesh(disc, LID, Vector3(0.0, 0.02, 0.16), Vector3(90.0, 0.0, 0.0)))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.42
	rim.outer_radius = 0.48
	root.add_child(_mesh(rim, LID.darkened(0.2), Vector3(0.0, 0.02, 0.18), Vector3(90.0, 0.0, 0.0)))
	var knob := SphereMesh.new()
	knob.radius = 0.08
	knob.height = 0.12
	root.add_child(_mesh(knob, LID.lightened(0.2), Vector3(0.0, 0.02, 0.21)))
	return root


## Y-shaped slingshot: a handle and two splayed prongs.
static func _slingshot() -> Node3D:
	var root := Node3D.new()
	root.name = "Slingshot"
	root.add_child(_box(Vector3(0.08, 0.4, 0.08), Vector3(0.0, 0.1, 0.0), WOOD))
	for side: float in [-1.0, 1.0]:
		root.add_child(_box(Vector3(0.07, 0.3, 0.07), Vector3(0.08 * side, 0.42, 0.0), WOOD,
				Vector3(0.0, 0.0, -25.0 * side)))
	return root


## Red ammo pouch on the left hip.
static func _pouch() -> Node3D:
	var root := Node3D.new()
	root.name = "Pouch"
	root.add_child(_box(Vector3(0.28, 0.28, 0.2), Vector3(0.42, -0.5, 0.05), POUCH))
	return root


## TEKS cap: a red dome with a forward brim and a white front badge.
static func _cap() -> Node3D:
	var root := Node3D.new()
	root.name = "Cap"
	var dome := SphereMesh.new()
	dome.radius = 0.58
	dome.height = 0.56
	root.add_child(_mesh(dome, CAP, Vector3(0.0, 0.85, 0.0)))
	root.add_child(_box(Vector3(0.8, 0.05, 0.45), Vector3(0.0, 0.62, 0.62), CAP.darkened(0.1)))
	root.add_child(_box(Vector3(0.32, 0.12, 0.03), Vector3(0.0, 0.8, 0.58), CARD))
	return root


## A fan of three playing cards.
static func _cards() -> Node3D:
	var root := Node3D.new()
	root.name = "Cards"
	for i in 3:
		root.add_child(_box(Vector3(0.22, 0.32, 0.02), Vector3(0.05 * (i - 1), 0.3, 0.01 * i), CARD,
				Vector3(0.0, 0.0, -20.0 * (i - 1))))
	return root


## Totoy's spiky black hair: a flattened black cap over the (bald, hat-hidden) Barbarian head
## and six cones standing out of it. Head-slot space: the head top is ~0.95 up, the face +Z.
static func _spiky_hair() -> Node3D:
	var root := Node3D.new()
	root.name = "Hair"
	var cap := SphereMesh.new()
	cap.radius = 0.57
	cap.height = 0.52
	root.add_child(_mesh(cap, HAIR, Vector3(0.0, 0.8, -0.04)))
	var spikes := [
		[Vector3(0.0, 1.02, 0.0), Vector3.ZERO],
		[Vector3(0.0, 0.98, 0.26), Vector3(35.0, 0.0, 0.0)],
		[Vector3(0.0, 0.96, -0.28), Vector3(-35.0, 0.0, 0.0)],
		[Vector3(0.28, 0.95, 0.0), Vector3(0.0, 0.0, -35.0)],
		[Vector3(-0.28, 0.95, 0.0), Vector3(0.0, 0.0, 35.0)],
		[Vector3(0.18, 0.96, 0.2), Vector3(25.0, 0.0, -25.0)],
	]
	for sp in spikes:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.13
		cone.height = 0.3
		root.add_child(_mesh(cone, HAIR, sp[0], sp[1]))
	return root


## Totoy's red headband: a ring round the head under the hair line.
static func _headband() -> Node3D:
	var root := Node3D.new()
	root.name = "Headband"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.53
	ring.outer_radius = 0.6
	var mi := _mesh(ring, RED, Vector3(0.0, 0.6, 0.0))
	mi.scale = Vector3(1.0, 1.0, 0.97)
	root.add_child(mi)
	return root


## Nene's black ponytail angled back and down from the back of her head, with a red tie.
static func _ponytail() -> Node3D:
	var root := Node3D.new()
	root.name = "Ponytail"
	var tail := CapsuleMesh.new()
	tail.radius = 0.1
	tail.height = 0.55
	root.add_child(_mesh(tail, HAIR, Vector3(0.0, 0.62, -0.68), Vector3(35.0, 0.0, 0.0)))
	var tie := SphereMesh.new()
	tie.radius = 0.08
	tie.height = 0.16
	root.add_child(_mesh(tie, RED, Vector3(0.0, 0.84, -0.52)))
	return root
