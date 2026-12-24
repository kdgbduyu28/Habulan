class_name MistShade
extends Enemy
## Mist shade (brain "shade"): after every swing it thins into mist, slips round the hero and
## gathers again in a swirl of light. Blows pass through the mist, but light (a spark, a reveal)
## holds it in one piece.

const FADE_TIME := 1.1
const FORM_TIME := 0.55
const LIGHT_TIME := 4.0

var _side := 1.0
var _lit_t := 0.0
var _swirl: MeshInstance3D = null
var _mist: Node3D = null  ## what is left of it while it is thin


func _ready() -> void:
	super._ready()
	_side = 1.0 if randf() < 0.5 else -1.0
	_swirl = EchoBellPost._glow_mesh(EchoBellPost._torus(), Color("#cfe8ff"))
	_swirl.position.y = 0.15
	add_child(_swirl)
	_mist = Node3D.new()
	_mist.visible = false
	add_child(_mist)
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 12
	puff.rings = 6
	for i in 4:
		var b := EchoBellPost._glow_mesh(puff, Color.WHITE)
		b.material_override = Flood._flat(Color("#dcecff"), 0.3)
		b.visible = true
		b.position = Vector3(0.38 * cos(TAU * float(i) / 4.0), 0.3 + 0.22 * float(i), 0.38 * sin(TAU * float(i) / 4.0))
		b.scale = Vector3(1.3, 0.5, 1.3) * (1.0 - 0.14 * float(i))
		_mist.add_child(b)


func is_hidden() -> bool:
	return _state == "fade"


## Light on it: it can't thin out.
func held_by_light() -> bool:
	return _lit_t > 0.0 or is_revealed()


func reveal(seconds: float) -> void:
	super.reveal(seconds)
	if _state == "fade":
		_enter("form")


func take_hit(info: HitInfo) -> void:
	if info == null:
		return
	if info.element == "spark":
		_lit_t = LIGHT_TIME
		if _state == "fade":
			_enter("form")
	elif _state == "fade":
		return
	super.take_hit(info)


func _decide(dist: float, seen: bool) -> String:
	match _state:
		"fade":
			return "form" if _state_time >= FADE_TIME else _state
		"form":
			return "chase" if _state_time >= FORM_TIME else _state
	var next := super._decide(dist, seen)
	if _state == "recover" and next == "chase" and not held_by_light():
		return "fade"
	return next


func _enter(next: String) -> void:
	super._enter(next)
	var thin := next == "fade"
	_figure.visible = not thin
	_mist.visible = thin
	if thin:
		_side = -_side
		remove_from_group("lockable")
		voice(1.4, -4.0)
	elif _alive:
		add_to_group("lockable")
	if _swirl != null:
		_swirl.visible = next == "form"


func _physics_process(delta: float) -> void:
	_lit_t = maxf(0.0, _lit_t - delta)
	super._physics_process(delta)
	if _mist != null and _mist.visible:
		_mist.rotation.y += delta * 3.0
	if _swirl != null and _swirl.visible:
		var r := lerpf(1.6, 0.35, clampf(_state_time / FORM_TIME, 0.0, 1.0))
		_swirl.scale = Vector3(r, 1.0, r)


func _move(delta: float) -> void:
	if _state != "fade" or target == null or not is_instance_valid(target):
		super._move(delta)
		return
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	var to := target.global_position - global_position
	to.y = 0.0
	_face_dir(to)
	# Along the path while far; round to the hero's side when near, never off an edge.
	var flat := _chase_dir().normalized()
	if to.length() <= 3.4:
		var near := to.normalized()
		flat = (near.cross(Vector3.UP) * _side - near * clampf(2.6 - to.length(), 0.0, 1.0)).normalized()
		if not _floor_ahead(flat):
			flat = Vector3.ZERO
	flat *= float(_def.get("speed", 3.0)) * 1.7 * speed_mult()
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()


func _floor_ahead(way: Vector3) -> bool:
	var from := global_position + way * 0.8 + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6, MASK_WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
