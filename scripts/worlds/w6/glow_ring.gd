class_name GlowRing
extends MeshInstance3D
## A flat glowing circle on the floor: World 6's one way to say "here, soon". It fills from the
## middle as `fill` goes from 0 to 1, so the moment it bites can be read without sound.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.8, 0.3, 1.0, 1.0);
uniform float fill = 0.0;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float rim = smoothstep(0.86, 0.93, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float inner = (1.0 - smoothstep(fill - 0.03, fill, r)) * step(0.01, fill);
	ALBEDO = tint.rgb * (1.0 + rim * 0.6);
	ALPHA = clamp(rim * 0.95 + inner * 0.45 + 0.1 * (1.0 - step(1.0, r)), 0.0, 1.0) * tint.a;
}
"""

static var _shader: Shader = null

var radius := 1.0
var _mat: ShaderMaterial = null


static func make(r: float, tint: Color) -> GlowRing:
	var g := GlowRing.new()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	g.radius = r
	var p := PlaneMesh.new()
	p.size = Vector2(r, r) * 2.0
	g.mesh = p
	g._mat = ShaderMaterial.new()
	g._mat.shader = _shader
	g._mat.set_shader_parameter("tint", tint)
	g.material_override = g._mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position.y = 0.07
	return g


func set_fill(k: float) -> void:
	_mat.set_shader_parameter("fill", clampf(k, 0.0, 1.0))


func set_tint(c: Color) -> void:
	_mat.set_shader_parameter("tint", c)


## Whether `p` stands inside it (on about the same floor).
func holds(p: Vector3) -> bool:
	var d := p - global_position
	return absf(d.y) < 1.2 and Vector2(d.x, d.z).length() <= radius
