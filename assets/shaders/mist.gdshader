shader_type spatial;
// A drifting sheet of mist lying in the ravines.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec3 color : source_color = vec3(0.4, 0.45, 0.6);
uniform float density = 0.6;
varying vec3 wp;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz * 0.12;
	float n = vnoise(p + TIME * 0.03) * 0.6 + vnoise(p * 2.3 - TIME * 0.05) * 0.4;
	ALBEDO = color;
	ALPHA = density * mix(0.35, 1.0, smoothstep(0.3, 0.7, n));
}
