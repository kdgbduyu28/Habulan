class_name BounceCap
extends Node3D
## A springy mushroom (marker `bounce`: `to` [col, row]). Stepping on it throws the hero in an
## arc that always lands on `to`, whoever they are.

const REACH := 0.8
const LIFT_TIME := 0.5

var marker_id := ""
var dest := Vector3.ZERO

## A column of rising air instead of a mushroom (`look: "updraft"`).
var updraft := false

static var _streak_mat: StandardMaterial3D = null

var _streaks: Array[MeshInstance3D] = []
var _rise := 0.0
var _cap: Node3D = null
var _cool := 0.0


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("bounce")
	var to := LayoutValidator.to_cell(m)
	dest = l.world_pos(to.x, to.y, float(LevelBuilder.floor_height(l.cell_at(to.x, to.y))))
	_cap = Node3D.new()
	add_child(_cap)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	BurrowLook.mushroom(pen, rng, Vector3.ZERO, 0.22, 0.95, Color("#c23a6a"), Color("#ff9ab0"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.45))
	_cap.add_child(mi)
	if str(m.get("look", "")) == "updraft":
		mi.queue_free()
		updraft = true
		_cap.add_child(_draft())


## A vent of rising air: a ring of stones and streaks going up.
func _draft() -> Node3D:
	var n := Node3D.new()
	var pen := MeshPen.new()
	for i in 9:
		var a := TAU * float(i) / 9.0
		pen.box(Vector3(cos(a) * 0.95, 0.08, sin(a) * 0.95), Vector3(0.34, 0.2, 0.26), Color("#8d8a86").darkened(0.1 * float(i % 3)), Basis(Vector3.UP, -a))
	var ring := MeshInstance3D.new()
	ring.mesh = pen.commit(Flora.material(Color.WHITE))
	n.add_child(ring)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var s := LevelBuilder.box_mesh(Vector3(0.05, 1.1, 0.05), Vector3(cos(a) * 0.6, 0.6, sin(a) * 0.6), Color("#e8f6ff"))
		s.material_override = _streak_material()
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(s)
		_streaks.append(s)
	return n


static func _streak_material() -> StandardMaterial3D:
	if _streak_mat == null:
		_streak_mat = StandardMaterial3D.new()
		_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_streak_mat.albedo_color = Color(0.91, 0.97, 1.0, 0.5)
	return _streak_mat


## The arc's flight time and extra height for a throw of `flat` metres that rises `rise`.
static func throw_time(flat: float, rise: float) -> float:
	return LIFT_TIME + 0.035 * flat + 0.05 * maxf(rise, 0.0)


static func throw_peak(flat: float, rise: float) -> float:
	return 1.4 + 0.08 * flat + 0.5 * maxf(rise, 0.0)


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if updraft:
		_rise += delta
		for i in _streaks.size():
			_streaks[i].position.y = 0.4 + fposmod(_rise * 2.6 + float(i) * 0.71, 3.2)
	var hero := Hero.current(get_tree())
	if hero == null or _cool > 0.0:
		return
	var d := hero.global_position - global_position
	if absf(d.y) < 0.7 and Vector2(d.x, d.z).length() < REACH and hero.velocity.y <= 0.5:
		throw(hero)


func throw(hero: Hero) -> void:
	var from := hero.global_position
	var flat := Vector2(dest.x - from.x, dest.z - from.z).length()
	var rise := dest.y - from.y
	var peak := throw_peak(flat, rise)
	var land := dest + Vector3.UP * 0.05
	var path := func(t: float) -> Vector3:
		return from.lerp(land, t) + Vector3.UP * 4.0 * peak * t * (1.0 - t)
	if not hero.traversal.start_ride(path, throw_time(flat, rise), dest):
		return
	_cool = 0.4
	if updraft:
		Audio.sfx("gust_blow", 1.3)
		return
	Audio.sfx("flutter", 0.7)
	var tw := create_tween()
	_cap.scale = Vector3(1.25, 0.45, 1.25)
	tw.tween_property(_cap, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
