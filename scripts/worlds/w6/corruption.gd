class_name Corruption
extends Node3D
## Ground gone bad (marker `corruption`: `cells`, `heart` [col, row]). Standing on it costs a
## quarter every BITE seconds, though a jump or a dash buys time. Break the beating heart (any
## blow, HEART_HITS of them) and the whole patch withers for good, which also counts as a switch.
## With `boss: true` it sleeps until Hari ng Kadiliman calls it up (`spread`), and has no heart.

const BITE := 1.1
const HEART_HITS := 4
const HIT_GAP := 0.18
const WITHER := 0.9
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float live = 1.0;
varying vec3 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = noise(at.xz * 1.1 + vec2(TIME * 0.12, -TIME * 0.09)) * 0.6 + noise(at.xz * 2.7 - vec2(TIME * 0.2)) * 0.4;
	float vein = 1.0 - smoothstep(0.0, 0.055, abs(n - 0.5));
	float pulse = 0.65 + 0.35 * sin(TIME * 2.6);
	ALBEDO = mix(vec3(0.09, 0.03, 0.13), vec3(0.86, 0.22, 0.95) * pulse, vein);
	ALPHA = (0.8 + 0.2 * vein) * smoothstep(0.0, 0.35, live) * step(n * 0.95, live) * COLOR.a;
}
"""

static var _shader: Shader = null

var marker_id := ""
var boss := false

var _cells: Dictionary = {}
var _size := 2.0
var _live := 1.0
var _on := true
var _bite := BITE
var _hits := 0
var _gap := 0.0
var _beat := 0.0
var _mat: ShaderMaterial = null
var _sheet: MeshInstance3D = null
var _heart: Node3D = null
var _box: Hurtbox = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	boss = bool(m.get("boss", false))
	_size = l.cell
	add_to_group("corruption")
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	var cells := LayoutValidator.marker_cells(m)
	for c in cells:
		_cells[c] = float(LevelBuilder.floor_height(l.cell_at(c.x, c.y)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := _size * 0.5
	for c: Vector2i in _cells:
		var at := l.world_pos(c.x, c.y, float(_cells[c]) + 0.1) - pos
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			# A corner that meets clean ground fades out.
			var full := true
			for o: Vector2i in [Vector2i(int(k.x), 0), Vector2i(0, int(k.y)), Vector2i(int(k.x), int(k.y))]:
				full = full and _cells.has(c + o)
			st.set_color(Color(1, 1, 1, 1.0 if full else 0.35))
			st.set_normal(Vector3.UP)
			st.add_vertex(at + Vector3(k.x * r, 0, k.y * r))
	_sheet = MeshInstance3D.new()
	_sheet.mesh = st.commit()
	_sheet.material_override = _mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)
	var h: Array = m.get("heart", [])
	if h.size() == 2 and not boss:
		var hy := float(LevelBuilder.floor_height(l.cell_at(int(h[0]), int(h[1]))))
		_build_heart(l.world_pos(int(h[0]), int(h[1]), hy) - pos)
	if boss:
		_on = false
		_live = 0.0
	_show()


func _build_heart(at: Vector3) -> void:
	_heart = Node3D.new()
	_heart.position = at
	add_child(_heart)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	for i in 7:  # roots gripping the ground
		var a := TAU * float(i) / 7.0 + rng.randf() * 0.4
		var o := Vector3(cos(a), 0, sin(a))
		pen.tube([Vector3(0, 0.75, 0), o * 0.5 + Vector3.UP * 0.5, o * 1.05 - Vector3.UP * 0.05], 0.12, 0.05, 5, Color("#2a1430"))
	pen.blob(Vector3(0, 0.85, 0), Vector3(0.45, 0.55, 0.42), Color("#4a1552"), Color("#e552ff"), rng, 0.22, 0.6, 9, 6)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.55))
	_heart.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = 1.4
	cs.shape = cyl
	cs.position.y = 0.7
	body.add_child(cs)
	_heart.add_child(body)
	_box = Hurtbox.new()
	_box.set_team("enemy")
	_box.owner_node = self
	var hs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.7
	cap.height = 1.8
	hs.shape = cap
	hs.position.y = 0.8
	_box.add_child(hs)
	_heart.add_child(_box)
	add_to_group("lockable")


## Whether its heart is broken (a link source).
func is_active() -> bool:
	return not _on and not boss


func is_alive() -> bool:
	return _on and _heart != null


func is_spread() -> bool:
	return _on


func lock_point() -> Vector3:
	return (_heart.global_position if _heart != null else global_position) + Vector3.UP * 0.8


func holds(p: Vector3) -> bool:
	var c := Vector2i(floori(p.x / _size), floori(p.z / _size))
	return _cells.has(c) and absf(p.y - float(_cells[c])) < 0.25


func take_hit(info: HitInfo) -> void:
	if not _on or _heart == null or info == null or _gap > 0.0:
		return
	_gap = HIT_GAP
	_hits += 2 if info.heavy else 1
	Audio.sfx_at("heart_hit", global_position + _heart.position, 0.9 + 0.12 * float(_hits))
	_beat = 1.0
	if _hits >= HEART_HITS:
		clear()


## Withers it: the ground is good again.
func clear() -> void:
	if not _on:
		return
	_on = false
	remove_from_group("lockable")
	if _box != null:
		_box.set_deferred("collision_layer", 0)
	if is_inside_tree():
		Audio.sfx_at("wither", lock_point(), 1.0, 3.0)
		var lv := get_tree().get_first_node_in_group("level") as Level
		if lv != null and _heart != null:
			lv.dust(lock_point(), 16, 1.6)


func spread() -> void:
	if _on:
		return
	_on = true
	_hits = 0
	_bite = BITE


func _physics_process(delta: float) -> void:
	_gap = maxf(0.0, _gap - delta)
	_beat = maxf(0.0, _beat - delta * 4.0)
	var want := 1.0 if _on else 0.0
	if _live != want:
		_live = move_toward(_live, want, delta / WITHER)
		_show()
	if _heart != null and _heart.visible:
		var s := 1.0 + 0.07 * maxf(0.0, sin(Time.get_ticks_msec() * 0.006)) + 0.25 * _beat
		_heart.scale = Vector3.ONE * s * maxf(0.02, _live)
		if _live <= 0.0:
			_heart.visible = false
			for b in _heart.find_children("*", "StaticBody3D", true, false):
				(b as StaticBody3D).collision_layer = 0
	if not _on or _live < 0.9:
		return
	var hero := Hero.current(get_tree())
	if hero == null or hero.state == Hero.State.DEAD or not holds(hero.global_position):
		_bite = minf(BITE, _bite + delta)
		return
	_bite -= delta
	if _bite <= 0.0:
		_bite = BITE
		Audio.sfx_at("heart_hit", hero.global_position, 0.6, -4.0)
		hero.hurt_by_what = "corruption"
		hero.take_damage(1, hero.global_position)


func _show() -> void:
	_mat.set_shader_parameter("live", _live)
	_sheet.visible = _live > 0.0
