// A flat red warning disc for boss wind-ups. `fill` grows 0 -> 1 over the wind-up.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.15, 0.12, 1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (d > 1.0) {
		discard;
	}
	float rim = smoothstep(0.86, 0.95, d) * (1.0 - smoothstep(0.97, 1.0, d));
	float inner = step(d, fill) * 0.35;
	float pulse = 0.75 + 0.25 * sin(TIME * 14.0);
	ALBEDO = color.rgb;
	ALPHA = clamp((rim * 0.9 + inner) * pulse, 0.0, 1.0);
}
