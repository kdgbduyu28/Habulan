shader_type spatial;
// The shrine's ceiling, seen from below only: stone slabs between heavy beams. The follow camera
// looks through it from above.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 stone : source_color = vec3(0.17, 0.19, 0.3);
uniform vec3 beam : source_color = vec3(0.09, 0.1, 0.17);

varying vec3 wp;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 slab = wp.xz / 2.0;
	vec3 col = stone * mix(0.8, 1.15, hash(floor(slab)));
	vec2 seam = abs(fract(slab) - 0.5);
	col *= mix(1.0, 0.6, step(0.47, max(seam.x, seam.y)));
	// Beams every 4 m, crossed by heavier ones every 12 m.
	float b = step(abs(fract(wp.z / 4.0) - 0.5), 0.07);
	b = max(b, step(abs(fract(wp.x / 12.0) - 0.5), 0.04));
	ALBEDO = mix(col, beam, b);
}
