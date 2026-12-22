shader_type spatial;
// The burrow's ceiling, seen from below only: packed earth under a weave of roots. The follow
// camera looks through it from above.
render_mode cull_back, shadows_disabled, unshaded;

uniform vec3 earth : source_color = vec3(0.12, 0.08, 0.06);
uniform vec3 root : source_color = vec3(0.24, 0.16, 0.1);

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

// One family of wandering roots: bright in the middle of each strand, 0 outside it.
float strands(vec2 p, float gap, float wide) {
	float bend = (vnoise(p * 0.22) - 0.5) * 5.0 + (vnoise(p * 0.8 + 9.0) - 0.5) * 0.9;
	float d = abs(fract((p.x + bend) / gap) - 0.5) * gap;
	return 1.0 - smoothstep(wide * 0.6, wide, d);
}

void fragment() {
	vec2 p = wp.xz;
	vec3 col = earth * mix(0.75, 1.2, vnoise(p * 0.7));
	float a = strands(p, 5.5, 0.55);
	float b = strands(p.yx + 17.0, 7.5, 0.7);
	float c = strands((p + p.yx * vec2(1.0, -1.0)) * 0.7 + 31.0, 4.0, 0.22);
	col = mix(col, root * 0.7, c);
	col = mix(col, root * 0.9, a);
	col = mix(col, root * 1.1, b);
	ALBEDO = col;
}
