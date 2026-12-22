class_name RootTunnel
extends Area3D
## A hole under the roots (marker `root_tunnel`: `to`, the id of its other end). With the Burrow
## Charm the hero crawls in and comes out at the other end.

const LAYER_INTERACT := 32

var marker_id := ""
var exit_pos := Vector3.ZERO


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	var other := LayoutValidator.cell_of(l.marker(str(m.get("to", ""))))
	if other.x >= 0:
		exit_pos = l.world_pos(other.x, other.y, float(LevelBuilder.floor_height(l.cell_at(other.x, other.y))))
	rotation.y = deg_to_rad(float(m.get("facing", 0.0)))
	add_to_group("interactable")
	add_to_group("root_tunnel")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.0
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	var pen := MeshPen.new()
	for i in 4:
		var r := 0.62 + 0.13 * float(i)
		var pts: Array = []
		for k in 9:
			var a := PI * float(k) / 8.0
			pts.append(Vector3(cos(a) * r, sin(a) * r * 1.05 - 0.05, -0.55 + 0.16 * float(i)))
		pen.tube(pts, 0.13, 0.13, 5, BurrowLook.ROOT if i % 2 else BurrowLook.ROOT_DARK)
	pen.blob(Vector3(0, 0.3, -0.55), Vector3(0.62, 0.66, 0.12), Color("#0c0806"), Color("#0c0806"), RandomNumberGenerator.new(), 0.0, 0.0, 10, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	add_child(mi)
	for s: float in [-1.0, 1.0]:
		var bud := LevelBuilder.box_mesh(Vector3(0.12, 0.12, 0.12), Vector3(s * 0.95, 0.9, -0.1), Color("#ffce6a"))
		bud.material_override = Toon.material(Color("#ffce6a"), false, Color("#ffce6a"))
		add_child(bud)


func open_to_hero() -> bool:
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	var s := level._save() if level != null else null
	return s != null and s.upgrades.has(Loadout.BURROW_CHARM)


func prompt() -> String:
	return "Crawl through" if open_to_hero() else "Needs the Burrow Charm"


func prompt_enabled() -> bool:
	return open_to_hero()


func interact(_hero: Hero) -> void:
	if not open_to_hero():
		return
	var level := get_tree().get_first_node_in_group("level")
	if level != null and level.has_method("use_tunnel"):
		level.call("use_tunnel", self)
