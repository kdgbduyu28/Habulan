class_name Pickup
extends Node3D
## A find lying in the level: gold, a material, a heart piece, a heart container or a folklore
## page. Collected on touch (within COLLECT_RADIUS of the hero), and drawn toward the hero
## within MAGNET_RADIUS. Collecting calls Level.collect_pickup(self), which records it on
## Level.result. Chests and enemies spill them; `heart` and `folklore` markers place them.

const KINDS: PackedStringArray = [
	"gold", "wood", "metal_scraps", "spirit_dust", "crystal_shards", "sacred_sap", "echo_fragments", "heart_piece", "heart_container", "folklore",
	"secret", "key_item",
]
const COLORS := {
	"gold": Color("#f2c94c"), "wood": Color("#8b5a2b"), "metal_scraps": Color("#9aa0a6"),
	"spirit_dust": Color("#9fe8ff"), "crystal_shards": Color("#b98cff"), "sacred_sap": Color("#f0a040"), "echo_fragments": Color("#8fd0e8"), "heart_piece": Color("#e0457b"),
	"heart_container": Color("#ff3355"), "folklore": Color("#f5ecd0"), "secret": Color("#9fe8ff"),
	"key_item": Color("#e8c45a"),
}
const COLLECT_RADIUS := 0.7
const MAGNET_RADIUS := 1.5
const MAGNET_SPEED := 8.0
const CHEST_HEIGHT := 0.5
const SPIN := 2.5

var kind := "gold"
var amount := 1
## Folklore page id (kind "folklore").
var page := ""
## Marker id when the level placed it (heart, folklore): a resumed level skips it once taken.
var marker_id := ""
## Counts as a secret when collected (a marker's `secret: true`).
var secret := false
## A `secret` marker's id in result.secrets (its `secret_id`, else the marker id).
var secret_id := ""
## A `key_item` marker's item ("shrine_key", "spirit_lantern"): goes to save.upgrades.
var item := ""
## A dialogue id the Level plays once this is picked up (marker `dialogue`).
var after_dialogue := ""
## Seconds before it can be collected or pulled (a chest's spill pops out first).
var arm_time := 0.0

var _taken := false
var _mesh: MeshInstance3D = null


## `p_kind` is one of KINDS (an unknown one warns and becomes gold).
func setup(p_kind: String, p_amount := 1) -> void:
	kind = p_kind
	if not KINDS.has(kind):
		push_warning("Pickup: unknown kind '%s', using gold." % kind)
		kind = "gold"
	amount = maxi(1, p_amount)
	add_to_group("pickup")
	var size := Vector3(0.3, 0.3, 0.3)
	if kind == "heart_container":
		size = Vector3(0.5, 0.5, 0.5)
	elif kind == "folklore":
		size = Vector3(0.4, 0.05, 0.3)
	elif kind == "secret":
		size = Vector3(0.32, 0.22, 0.26)  # a small glowing stone
	elif kind == "key_item":
		size = Vector3(0.45, 0.45, 0.12)
	_mesh = LevelBuilder.box_mesh(size, Vector3(0, CHEST_HEIGHT, 0), COLORS.get(kind, Color.WHITE))
	_mesh.material_override = Toon.material(COLORS.get(kind, Color.WHITE), true, COLORS.get(kind, Color.WHITE))
	add_child(_mesh)


## From a `heart` or `folklore` marker.
func setup_marker(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	secret = bool(m.get("secret", false))
	after_dialogue = str(m.get("dialogue", ""))
	match str(m.get("type", "")):
		"heart":
			setup("heart_container")
		"folklore":
			page = str(m.get("page", marker_id))
			setup("folklore")
		"secret":
			secret_id = str(m.get("secret_id", marker_id))
			setup("secret")
		"key_item":
			item = str(m.get("item", marker_id))
			setup("key_item")
		_:
			setup(str(m.get("kind", "gold")), int(m.get("amount", 1)))


func is_taken() -> bool:
	return _taken


func _physics_process(delta: float) -> void:
	if _taken:
		return
	if _mesh != null:
		_mesh.rotation.y += SPIN * delta
	if arm_time > 0.0:
		arm_time = maxf(0.0, arm_time - delta)
		return
	var hero := Hero.current(get_tree()) if is_inside_tree() else null
	if hero == null or hero.state == Hero.State.DEAD:
		return
	var target := hero.global_position + Vector3.UP * CHEST_HEIGHT
	var here := global_position + Vector3.UP * CHEST_HEIGHT
	var d := here.distance_to(target)
	if d <= COLLECT_RADIUS:
		collect()
	elif d <= MAGNET_RADIUS:
		global_position = global_position.move_toward(hero.global_position, MAGNET_SPEED * delta)


## Records it on the running Level and removes it. Safe to call twice. `quiet` (the Level
## banking what is left at the end of a run) skips the sound and toast.
func collect(quiet := false) -> void:
	if _taken:
		return
	_taken = true
	visible = false
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("collect_pickup"):
		level.call("collect_pickup", self, quiet)
	queue_free()
