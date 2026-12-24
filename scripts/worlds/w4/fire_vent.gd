class_name FireVent
extends Node3D
## Burning ground (marker `fire_vent`: `cells`, default its own; `off`, `on` seconds, `shift`). It
## smokes and glows for TELL before it burns. Three blows, one heavy blow or a gust at the vent put
## it out for good. A puzzle source: on once it is out. `quest` and `target` count it.

signal active_changed(on: bool)

const TELL := 1.1
const REACH := 0.95
const HITS := 3
const HOT := Color("#ff7a2a")

var marker_id := ""
var quest := ""
var target := ""
var off := 2.6
var on := 1.6
var damage_q := 2

var _t := 0.0
var _left := HITS
var _out := false
var _phase := "cold"
var _spots: Array[Vector3] = []
var _flames: MeshInstance3D = null
var _glow: MeshInstance3D = null
var _smoke: MultiMeshInstance3D = null
var _light: OmniLight3D = null
var _hurtbox: Hurtbox = null


## "cold", "warn" or "burn" at `t` seconds into the cycle.
static func phase_at(t: float, p_off: float, p_on: float) -> String:
	var at := fposmod(t, p_off + TELL + p_on)
	if at < p_off:
		return "cold"
	return "warn" if at < p_off + TELL else "burn"


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	quest = str(m.get("quest", ""))
	target = str(m.get("target", ""))
	off = float(m.get("off", 2.6))
	on = float(m.get("on", 1.6))
	_t = float(m.get("shift", 0.0))
	add_to_group("fire_vent")
	var cells := LayoutValidator.marker_cells(m)
	if cells.is_empty():
		cells.append(LayoutValidator.cell_of(m))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	var ground := MeshPen.new()
	var hot := MeshPen.new()
	var fire := MeshPen.new()
	# The vent itself: a ring of split stones, white ones round a vent somebody asked about.
	for i in 7:
		var a := TAU * float(i) / 7.0
		ground.blob(Vector3(cos(a) * 0.62, 0.08, sin(a) * 0.62), Vector3(0.24, 0.2, 0.2), Color("#8a8478") if target != "" else Color("#2a2422"),
				Color("#f4eee0") if target != "" else Color("#5c524c"), rng, 0.15, 0.0, 6, 3)
	var smoke := PackedVector3Array()
	for c in cells:
		var at := l.world_pos(c.x, c.y, float(LevelBuilder.floor_height(l.cell_at(c.x, c.y)))) - pos
		at.y += 0.02
		_spots.append(at)
		for i in 5:
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a))
			ground.box(at + d * rng.randf_range(0.2, 0.7) + Vector3.UP * 0.02, Vector3(rng.randf_range(0.5, 0.9), 0.03, rng.randf_range(0.4, 0.8)), Color("#241e1c"), Basis(Vector3.UP, a))
			hot.box(at + d * rng.randf_range(0.1, 0.6) + Vector3.UP * 0.045, Vector3(0.09, 0.03, rng.randf_range(0.5, 0.95)), HOT, Basis(Vector3.UP, rng.randf() * TAU))
		for i in 6:
			var a := TAU * float(i) / 6.0 + rng.randf()
			var at2 := at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.72)
			var h := rng.randf_range(0.8, 1.7)
			fire.tube([at2, at2 + Vector3(0.05, h * 0.45, 0), at2 + Vector3(-0.06, h, 0.05)], 0.26, 0.02, 5, HOT, 0.0, 1.0)
			fire.tube([at2 + Vector3(0.03, 0, 0.03), at2 + Vector3(0, h * 0.6, 0)], 0.15, 0.02, 4, Color("#ffe08a"), 0.0, 1.0)
		for i in 3:
			smoke.append(at + Vector3(rng.randf_range(-0.5, 0.5), 0.6 + 0.5 * float(i), rng.randf_range(-0.5, 0.5)))
	_mesh(ground, 0.0)
	_glow = _mesh(hot, 0.9)
	_flames = _mesh(fire, 1.0)
	_smoke = WoodLook.puffs(smoke, 1.3, Color(0.35, 0.3, 0.28, 0.5))
	add_child(_smoke)
	_light = OmniLight3D.new()
	_light.light_color = HOT
	_light.omni_range = 6.0
	_light.light_energy = 1.6
	_light.position.y = 1.0
	add_child(_light)
	_hurtbox = LevelBuilder.make_hurtbox(self, Vector3(1.5, 1.2, 1.5), Vector3(0, 0.6, 0))
	add_child(_hurtbox)
	_show()


func _mesh(pen: MeshPen, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, glow))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func is_active() -> bool:
	return _out


func phase() -> String:
	return "out" if _out else _phase


func burns_at(p: Vector3) -> bool:
	if _out or _phase != "burn":
		return false
	for s in _spots:
		var d := p - (global_position + s)
		if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < REACH:
			return true
	return false


func _physics_process(delta: float) -> void:
	if _out:
		return
	_t += delta
	var next := phase_at(_t, off, on)
	if next != _phase:
		_phase = next
		_show()
		if next == "warn":
			Audio.sfx_at("fire_hiss", global_position, 1.0, -2.0)
		elif next == "burn":
			Audio.sfx_at("fire_whoosh", global_position)
	if _phase == "burn":
		_flames.scale = Vector3(1.0, 0.85 + 0.2 * sin(_t * 13.0), 1.0)
		var hero := Hero.current(get_tree())
		if hero != null and burns_at(hero.global_position):
			var info := HitInfo.new()
			info.damage_q = damage_q
			info.damage = 0
			info.from_pos = global_position
			info.unblockable = true
			hero.take_hit(info)


func _show() -> void:
	_glow.visible = not _out and _phase != "cold"
	_flames.visible = not _out and _phase == "burn"
	_light.visible = _flames.visible
	WoodLook.show(_smoke, 0.0 if _out else (0.35 if _phase == "cold" else 1.0))


func take_hit(info: HitInfo) -> void:
	if _out or info == null:
		return
	_left -= HITS if info.heavy or info.element == "gust" else 1
	Audio.sfx_at("fire_hiss", global_position, 1.3)
	if _left <= 0:
		put_out()


func put_out() -> void:
	if _out:
		return
	_out = true
	_show()
	_hurtbox.set_deferred("collision_layer", 0)
	_hurtbox.set_deferred("monitorable", false)
	active_changed.emit(true)
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv == null:
		return
	lv.dust(global_position + Vector3.UP * 0.4, 12, 1.2)
	Audio.sfx_at("fire_hiss", global_position, 0.7, 3.0)
	if target != "":
		SideWork.count(self, quest, target, "Root vent put out")
