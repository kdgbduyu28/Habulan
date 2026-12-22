shader_type spatial;
// Moonlight falling through a hole in the roof. UV.y runs 0 at the hole to 1 at the floor.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec3 color : source_color = vec3(0.6, 0.7, 1.0);
uniform float strength = 0.2;

void fragment() {
	// Fades out where a side is seen edge-on, so the cone has no outline.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float drift = 0.85 + 0.15 * sin(TIME * 0.5 + UV.x * 18.0);
	ALBEDO = color;
	ALPHA = strength * smoothstep(0.0, 0.8, facing) * mix(1.0, 0.25, UV.y) * drift;
}
