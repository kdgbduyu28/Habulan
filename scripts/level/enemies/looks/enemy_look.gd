class_name EnemyLook
extends Node3D
## A code-built enemy body: toon primitives with procedural animation. Subclasses build their
## parts in _build() in "look units" (a 1.1-unit-tall frame, like the placeholder Figure); the
## look scales itself by height / UNIT. Layers:
##   self (scale) > body() "LookBody" (tell lean/raise, hit squash, death sink) > _sway "Sway"
##   (the idle bob and sway) > parts.
## body() has the same contract as Figure.body(): every MeshInstance3D under it is the enemy's
## for the white flash, the wind-up flashes and the material looks.

const UNIT := 1.1
const TELL_RAISE := 0.15
const TELL_LEAN_DEG := 15.0
const TELL_TIME := 0.12
const HIT_SQUASH := Vector3(1.15, 0.8, 1.15)
const HIT_TIME := 0.12
const EYE_GLOW := Color("#ffcc55")

## Off only to picture the loose pieces (tools/dev/shot_join.gd).
static var joining := true

var color := Color("#4f7a3a")
var accent := Color("#1e2a18")
var height := UNIT

var _body: Node3D = null
var _sway: Node3D = null
var _t := 0.0
var _tell_tween: Tween = null
var _hit_tween: Tween = null
var _telling := false
var _recoil_tween: Tween = null


## Builds the look for enemy definition `def` (its `color`), `p_height` tall.
func build(def: Dictionary, p_height: float) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	color = Color.html(str(def.get("color", "#4f7a3a")))
	accent = color.darkened(0.55)
	height = p_height
	scale = Vector3.ONE * (height / UNIT)
	_body = Node3D.new()
	_body.name = "LookBody"
	add_child(_body)
	_sway = Node3D.new()
	_sway.name = "Sway"
	_body.add_child(_sway)
	_build(def)
	if joining:
		_join_still_parts()


## One mesh per moving part instead of one per piece. Pieces with a name, and those this look's own
## variables hold, move or change by themselves and stay as they are.
func _join_still_parts() -> void:
	var held: Array = []
	for p in get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_gather(get(p.name), held)
	var parts: Array = [_sway]
	for part in _sway.find_children("*", "Node3D", true, false):
		if part.get_child_count() > 0:
			parts.append(part)
	for part: Node3D in parts:
		for c in part.get_children():
			if not str(c.name).begins_with("@"):
				held.append(c)
		Toon.join(part, held)


func _gather(v: Variant, into: Array) -> void:
	if v is Array:
		for x in v:
			_gather(x, into)
	elif v is Dictionary:
		for x in v.values():
			_gather(x, into)
	elif v is MeshInstance3D:
		into.append(v)


## Subclasses add their parts under _sway (or pivots under it).
func _build(_def: Dictionary) -> void:
	pass


func body() -> Node3D:
	return _body


## Per-frame procedural idle (the enemy calls this from its physics step).
func idle(delta: float) -> void:
	_t += delta
	if _sway == null:
		return
	_idle(_t)


## Default idle: a slow bob and a slight sway.
func _idle(t: float) -> void:
	_sway.position.y = 0.03 * sin(t * 3.0)
	_sway.rotation.z = deg_to_rad(3.0) * sin(t * 1.7)


## The wind-up tell: lean back and rise TELL_RAISE (look units), or settle back.
func tell(on: bool) -> void:
	if _body == null or on == _telling:
		return
	_telling = on
	if _tell_tween != null:
		_tell_tween.kill()
	if not is_inside_tree():
		_body.position.y = TELL_RAISE if on else 0.0
		_body.rotation.x = deg_to_rad(TELL_LEAN_DEG) if on else 0.0
		return
	_tell_tween = create_tween().set_parallel(true)
	_tell_tween.tween_property(_body, "position:y", TELL_RAISE if on else 0.0, TELL_TIME)
	# +X tips the head toward +Z: the back, away from the target.
	_tell_tween.tween_property(_body, "rotation:x", deg_to_rad(TELL_LEAN_DEG) if on else 0.0, TELL_TIME)


func is_telling() -> bool:
	return _telling


## A hit squash: HIT_SQUASH and back over HIT_TIME.
func hit() -> void:
	if _body == null or not is_inside_tree():
		return
	if _hit_tween != null:
		_hit_tween.kill()
	_body.scale = HIT_SQUASH
	_hit_tween = create_tween()
	_hit_tween.tween_property(_body, "scale", Vector3.ONE, HIT_TIME)


## Thrown back along `dir` (this look's space) and swaying upright again; `weight` 0..2.
func recoil(dir: Vector3, weight: int) -> void:
	if not is_inside_tree():
		return
	if _recoil_tween != null:
		_recoil_tween.kill()
	var a := 0.24 + 0.17 * weight
	# Tipping the head toward `dir` turns about the flat axis square to it.
	rotation = Vector3(dir.z * a, 0.0, -dir.x * a)
	position = Vector3(dir.x, 0.0, dir.z) * 0.06 * (1 + weight)
	_recoil_tween = create_tween().set_parallel(true)
	_recoil_tween.tween_property(self, "rotation", Vector3.ZERO, 0.32 + 0.1 * weight) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.07 + 0.03 * weight)
	_recoil_tween.tween_property(self, "position", Vector3.ZERO, 0.2).set_ease(Tween.EASE_OUT)


## Sinks and shrinks to nothing over `time`.
func die(time: float) -> void:
	if _body == null:
		return
	if _tell_tween != null:
		_tell_tween.kill()
	if _hit_tween != null:
		_hit_tween.kill()
	if not is_inside_tree():
		_body.scale = Vector3.ZERO
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_body, "position:y", -0.6, time)
	tw.tween_property(_body, "scale", Vector3.ONE * 0.01, time)


# --- building helpers ------------------------------------------------------------------------

## Every ball, tube and box asked for so far, by its measures. Making one costs far more than placing
## it, and a creature has forty: called in by three in the middle of a fight they stopped the game.
## A look that changes one's shape takes its own first (_own_mesh).
static var _shapes: Dictionary = {}


## The shared mesh for `key`, from `make` the first time.
static func _shape(key: Array, make: Callable) -> Mesh:
	if not _shapes.has(key):
		_shapes[key] = make.call()
	return _shapes[key]


## `mi`'s mesh as a copy of its own, to be changed.
func _own_mesh(mi: MeshInstance3D) -> Mesh:
	mi.mesh = mi.mesh.duplicate() as Mesh
	return mi.mesh


func _part(mesh: Mesh, col: Color, at: Vector3, rot_deg := Vector3.ZERO, parent: Node3D = null,
		outline := true, emission := Color.BLACK) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(col, outline, emission)
	mi.position = at
	mi.rotation_degrees = rot_deg
	(parent if parent != null else _sway).add_child(mi)
	return mi


func _sphere(r: float, col: Color, at: Vector3, parent: Node3D = null, h := -1.0) -> MeshInstance3D:
	var sm := _shape(["sphere", r, h], func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = r
		m.height = h if h > 0.0 else r * 2.0
		m.radial_segments = 16
		m.rings = 8
		return m)
	return _part(sm, col, at, Vector3.ZERO, parent)


func _capsule(r: float, h: float, col: Color, at: Vector3, rot_deg := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var cm := _shape(["capsule", r, h], func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = maxf(h, r * 2.0)
		m.radial_segments = 12
		m.rings = 4
		return m)
	return _part(cm, col, at, rot_deg, parent)


func _cone(r: float, h: float, col: Color, at: Vector3, rot_deg := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var cm := _shape(["cone", r, h], func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 8
		return m)
	return _part(cm, col, at, rot_deg, parent)


func _cylinder(r: float, h: float, col: Color, at: Vector3, rot_deg := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var cm := _shape(["cylinder", r, h], func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 8
		return m)
	return _part(cm, col, at, rot_deg, parent)


func _box(size: Vector3, col: Color, at: Vector3, rot_deg := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var bm := _shape(["box", size], func() -> Mesh:
		var m := BoxMesh.new()
		m.size = size
		return m)
	return _part(bm, col, at, rot_deg, parent)


## A glowing eye (unshaded-looking: emissive, no outline).
func _eye(r: float, col: Color, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var sm := _shape(["eye", r], func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 8
		m.rings = 4
		return m)
	return _part(sm, col, at, Vector3.ZERO, parent, false, col)


func _pivot(pivot_name: String, at: Vector3, parent: Node3D = null) -> Node3D:
	var p := Node3D.new()
	p.name = pivot_name
	p.position = at
	(parent if parent != null else _sway).add_child(p)
	return p


## Makes `kind`'s body once and throws it away: its shapes stay behind, so that the first one to
## turn up in a fight costs no more than the next.
static func make_ready(kind: String) -> void:
	var def := Db.enemy(kind)
	var one := for_kind(kind, def)
	one.build(def, Figure.BASE_HEIGHT)
	one.free()


## The look for an enemy kind / brain (Enemy._make_look's default).
static func for_kind(kind: String, def: Dictionary) -> EnemyLook:
	var pack := WorldPacks.make_look(kind, def)
	if pack != null:
		return pack
	match str(def.get("brain", "melee")):
		"flier":
			return BatLook.new()
		"ranged":
			return WispLook.new()
		"boss_aswang":
			return AswangLook.new()
		"nest":
			return CoreLook.new() if kind == "workshop_core" else NestLook.new()
		"beetle":
			return BeetleLook.new()
		"brute":
			return BruteLook.new()
		"decoy":
			return DecoyLook.new()
		"boss_king":
			return KingLook.new()
	match kind:
		"burrow_mite":
			return MiteLook.new()
		"tin_soldier":
			return SoldierLook.new()
	if kind.begins_with("root_husk"):
		return HuskLook.new()
	return ImpLook.new()
