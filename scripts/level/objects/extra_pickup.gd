class_name ExtraPickup
extends Area3D
## A hero-only extra, in group "interactable" and coloured as its hero. Only `hero_for` can
## collect it; other heroes see it greyed and the prompt reads "Only <Name>". With `hidden` set
## it is also in group "hidden": invisible and uncollectable until revealed (for the reveal
## time). `reward` ({gold?, wood?, ..., heart_piece?: bool}) is paid the first time it is ever
## found. Collecting calls Level.collect_extra(marker_id, reward).

const LAYER_INTERACT := 32

var marker_id := ""
var hero_for := ""
var reward: Dictionary = {}
var hidden := false

var _shown := true
var _taken := false
var _reveal_t := 0.0
var _gem: MeshInstance3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	hero_for = str(m.get("hero", ""))
	var r: Variant = m.get("reward", {})
	reward = r if r is Dictionary else {}
	hidden = bool(m.get("hidden", false))
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.6
	cs.shape = sph
	cs.position = Vector3(0, 0.6, 0)
	add_child(cs)
	_gem = LevelBuilder.box_mesh(Vector3(0.35, 0.35, 0.35), Vector3(0, 0.7, 0), _hero_color())
	_gem.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	add_child(_gem)
	if hidden:
		add_to_group("hidden")
		_set_shown(false)


func _hero_color() -> Color:
	return Db.hex_color(str(Db.hero_def(hero_for).get("color", "#ffffff")))


## Level calls this once the hero is spawned: other heroes see the extra greyed.
func refresh_for(hero_id: String) -> void:
	if _gem != null:
		_gem.material_override = Toon.material(_hero_color() if hero_id == hero_for else Color("#6a6a6a"))


func reveal(seconds: float) -> void:
	if not hidden or _taken:
		return
	_reveal_t = maxf(_reveal_t, seconds)
	_set_shown(true)


func collectable_by(hero: Hero) -> bool:
	return hero != null and _shown and not _taken and hero.hero_id == hero_for


func prompt() -> String:
	var hero := Hero.current(get_tree()) if is_inside_tree() else null
	if hero != null and hero.hero_id == hero_for:
		return "Take extra"
	return "Only %s" % str(Db.hero_def(hero_for).get("name", hero_for))


func interact(hero: Hero) -> void:
	if not collectable_by(hero):
		return
	_taken = true
	_set_shown(false)
	var level := get_tree().get_first_node_in_group("level")
	if level != null and level.has_method("collect_extra"):
		level.call("collect_extra", marker_id, reward)
	queue_free()


func _physics_process(delta: float) -> void:
	if not hidden or _reveal_t <= 0.0:
		return
	_reveal_t -= delta
	if _reveal_t <= 0.0:
		_reveal_t = 0.0
		_set_shown(false)


func _set_shown(on: bool) -> void:
	_shown = on and not _taken
	visible = _shown
	set_deferred("monitorable", _shown)
