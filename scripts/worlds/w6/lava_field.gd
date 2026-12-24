class_name LavaField
extends Node3D
## Lava in a chasm (marker `lava`: `cells` over a void, `h` of the banks). Black crust drifting
## over bright cracks, slow and never shiny, so it can't be taken for water. Touching it is a
## fall: the same quarters lost, back to the last safe ground.

const DROP := 0.7
const SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(at.x * 0.7 + TIME * 0.8) * cos(at.z * 0.6 - TIME * 0.6) * 0.06;
}
void fragment() {
	vec2 p = at.xz * 0.62 + vec2(TIME * 0.05, TIME * 0.03);
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float h = hash(cell + o);
			vec2 q = o + vec2(0.5 + 0.38 * sin(TIME * 0.3 + h * 6.28), 0.5 + 0.38 * cos(TIME * 0.25 + h * 17.0)) - f;
			float d = dot(q, q);
			if (d < a) { b = a; a = d; id = h; } else if (d < b) { b = d; }
		}
	}
	float crack = 1.0 - smoothstep(0.02, 0.26, sqrt(b) - sqrt(a));
	float beat = 0.82 + 0.18 * sin(TIME * 1.3 + id * 6.28);
	vec3 crust = mix(vec3(0.075, 0.03, 0.035), vec3(0.2, 0.06, 0.04), id);
	vec3 hot = mix(vec3(0.95, 0.22, 0.03), vec3(1.0, 0.78, 0.24), crack * crack);
	ALBEDO = mix(crust, hot * beat, crack);
}
"""

static var _mat: ShaderMaterial = null

var marker_id := ""

var _cells: Dictionary = {}
var _size := 2.0
var _top := 0.0
var _burnt := 0.0


static func material() -> ShaderMaterial:
	if _mat == null:
		var s := Shader.new()
		s.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = s
	return _mat


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	_size = l.cell
	_top = float(int(m.get("h", 0))) - DROP
	add_to_group("lava")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var mid := Vector3.ZERO
	var cells := LayoutValidator.marker_cells(m)
	for c in cells:
		_cells[c] = true
		var at := l.world_pos(c.x, c.y, _top) - pos
		mid += at / float(cells.size())
		var r := _size * 0.5
		for k: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, -r), Vector2(r, r), Vector2(-r, r)]:
			st.add_vertex(at + Vector3(k.x, 0, k.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var glow := OmniLight3D.new()
	glow.position = mid + Vector3.UP * 1.6
	glow.light_color = Color("#ff7a30")
	glow.light_energy = 1.5
	glow.omni_range = clampf(sqrt(float(cells.size())) * 2.6, 5.0, 16.0)
	add_child(glow)


func holds(p: Vector3) -> bool:
	return p.y < _top + 0.12 and _cells.has(Vector2i(floori(p.x / _size), floori(p.z / _size)))


func _physics_process(delta: float) -> void:
	_burnt = maxf(0.0, _burnt - delta)
	var hero := Hero.current(get_tree())
	if hero == null or _burnt > 0.0 or hero.state == Hero.State.DEAD or hero.state == Hero.State.RIDE or not holds(hero.global_position):
		return
	_burnt = 0.5
	Audio.sfx_at("lava_hiss", hero.global_position, 1.0, 3.0)
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.sparks(hero.global_position + Vector3.UP * 0.4, Color("#ff9a40"))
		lv._fall_out()
