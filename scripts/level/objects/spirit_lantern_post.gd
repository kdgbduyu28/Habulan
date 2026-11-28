class_name SpiritLanternPost
extends Brazier
## A spirit lantern post (marker `spirit_lantern_post`, optional `lit`): a brazier variant, a
## tall post with a cage. Lit by a spark hit, by a lit Torch coming close, or by interacting
## with empty hands: a KINDLE_TIME "kindle" where the hero stands still, cancelled by any hit
## or step away (the all-hero fallback). Lit, it is a puzzle source and a "light_source" whose
## light reaches LIGHT_RADIUS (so hidden wisps near it show). douse() puts it out again (the
## Aswang's phase 2); it can be re-lit the same ways.

const POST_H := 2.2
const KINDLE_TIME := 3.0
const LIGHT_RADIUS := 6.0
## Moving this far (flat) from where the kindle started cancels it.
const KINDLE_MOVE := 0.5
const FLAME_COLOR := Color("#ffb347")
const UNLIT_COLOR := Color("#3a3a3a")
const WOOD := Color("#3e2f22")
const POST_MODEL := "halloween/post_lantern.gltf"
## How far (model units) the KayKit post's arm reaches toward +Z: where its lantern hangs.
const POST_ARM := 1.0

## Read by Wisp: how far this light reaches.
var light_radius := LIGHT_RADIUS

var _kindler: Hero = null
var _kindle_t := 0.0
var _kindle_from := Vector3.ZERO
var _cage: MeshInstance3D = null
var _area: KindleArea = null


## The interact volume ("Kindle" prompt) at the post's foot.
class KindleArea extends Area3D:
	var post: SpiritLanternPost = null

	func prompt() -> String:
		return post.kindle_prompt() if post != null else "Kindle"

	func prompt_enabled() -> bool:
		return post != null and post.can_kindle(Hero.current(get_tree()) if is_inside_tree() else null)

	func interact(hero: Hero) -> void:
		if post != null:
			post.start_kindle(hero)


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("spirit_lantern_post")
	var post := Kit.model_mesh(POST_MODEL, "post_lantern")
	if post != null:
		# The KayKit lantern post; its arm reaches over the glowing cage, which hangs at the
		# post's axis as before.
		var k := (POST_H + 0.5) / maxf(Kit.model_height(post), 0.01)
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = post
		mi.scale = Vector3.ONE * k
		mi.position = Vector3(0, 0, -POST_ARM * k)
		add_child(mi)
	else:
		add_child(LevelBuilder.box_mesh(Vector3(0.18, POST_H, 0.18), Vector3(0, POST_H * 0.5, 0), WOOD))
		add_child(LevelBuilder.box_mesh(Vector3(0.6, 0.08, 0.08), Vector3(0, POST_H - 0.05, 0), WOOD))
	_cage = LevelBuilder.box_mesh(Vector3(0.42, 0.5, 0.42), Vector3(0, POST_H + 0.25, 0), UNLIT_COLOR)
	add_child(_cage)
	_flame = Torch.flame_mesh(0.16)
	_flame.material_override = Toon.material(FLAME_COLOR, false, FLAME_COLOR)
	_flame.position = Vector3(0, POST_H + 0.25, 0)
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = FLAME_COLOR
	_light.omni_range = LIGHT_RADIUS
	_light.light_energy = 1.5
	_light.position = Vector3(0, POST_H + 0.4, 0)
	add_child(_light)
	# Spark hits anywhere on the post; melee and the rest do nothing (take_hit checks spark).
	add_child(LevelBuilder.make_hurtbox(self, Vector3(0.8, POST_H + 0.6, 0.8), Vector3(0, (POST_H + 0.6) * 0.5, 0)))
	_sensor = Area3D.new()
	_sensor.name = "TorchSensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASK_INTERACT
	_sensor.monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = REACH
	cs.shape = sph
	cs.position = Vector3(0, 1.0, 0)
	_sensor.add_child(cs)
	add_child(_sensor)
	_area = KindleArea.new()
	_area.name = "Kindle"
	_area.post = self
	_area.collision_layer = MASK_INTERACT
	_area.collision_mask = 0
	_area.monitoring = false
	var acs := CollisionShape3D.new()
	var asph := SphereShape3D.new()
	asph.radius = 1.0
	acs.shape = asph
	acs.position = Vector3(0, 0.8, 0)
	_area.add_child(acs)
	add_child(_area)
	_show(false)
	_refresh_look()
	if bool(m.get("lit", false)):
		light()


func kindle_area() -> Area3D:
	return _area


func is_kindling() -> bool:
	return _kindler != null


## 0..1 of the current kindle.
func kindle_progress() -> float:
	return clampf(_kindle_t / KINDLE_TIME, 0.0, 1.0) if _kindler != null else 0.0


func kindle_prompt() -> String:
	if _kindler != null:
		return "Kindling %d%%" % int(kindle_progress() * 100.0)
	return "Kindle"


## Empty hands and an unlit post.
func can_kindle(hero: Hero) -> bool:
	return not lit and hero != null and hero.carrying == null and hero.state != Hero.State.DEAD


## Starts the 3 s kindle (the hero stays put; any hit or step away cancels it).
func start_kindle(hero: Hero) -> void:
	if not can_kindle(hero) or _kindler != null:
		return
	_kindler = hero
	_kindle_t = 0.0
	_kindle_from = hero.global_position
	if not hero.hurt.is_connected(_on_kindler_hurt):
		hero.hurt.connect(_on_kindler_hurt)


func cancel_kindle() -> void:
	if _kindler != null and is_instance_valid(_kindler) and _kindler.hurt.is_connected(_on_kindler_hurt):
		_kindler.hurt.disconnect(_on_kindler_hurt)
	_kindler = null
	_kindle_t = 0.0


func _on_kindler_hurt(_quarters: int) -> void:
	cancel_kindle()


func light() -> void:
	var was := lit
	super.light()
	if not was:
		cancel_kindle()
		_refresh_look()


## Puts the flame out (it can be re-lit).
func douse() -> void:
	if not lit:
		return
	lit = false
	_show(false)
	remove_from_group("light_source")
	_refresh_look()
	active_changed.emit(false)


func _refresh_look() -> void:
	if _cage != null:
		_cage.material_override = Toon.material(FLAME_COLOR, true, FLAME_COLOR) if lit else Toon.material(UNLIT_COLOR)
	if _area != null:
		if lit and _area.is_in_group("interactable"):
			_area.remove_from_group("interactable")
		elif not lit and not _area.is_in_group("interactable"):
			_area.add_to_group("interactable")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _kindler == null:
		return
	if not is_instance_valid(_kindler) or lit:
		cancel_kindle()
		return
	var moved := _kindler.global_position - _kindle_from
	moved.y = 0.0
	var st := _kindler.state
	if moved.length() > KINDLE_MOVE or st == Hero.State.HURT or st == Hero.State.DEAD \
			or st == Hero.State.DODGE or _kindler.carrying != null:
		cancel_kindle()
		return
	_kindle_t += delta
	if _kindle_t >= KINDLE_TIME:
		light()
