shader_type spatial;
// Rivers and ponds: slow bands of current, foam where the mask says land is close, moon glints.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 mask_size = vec2(100.0, 100.0);
uniform vec3 deep : source_color = vec3(0.05, 0.12, 0.2);
uniform vec3 shallow : source_color = vec3(0.12, 0.25, 0.33);
uniform vec3 foam : source_color = vec3(0.6, 0.72, 0.8);
uniform vec2 flow = vec2(0.05, 0.5);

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
	vec2 p = wp.xz;
	vec2 drift = p - flow * TIME;
	float a = vnoise(drift * vec2(1.1, 0.45));
	float b = vnoise(drift * vec2(2.6, 1.0) + 17.0 + a);
	float inside = texture(mask, p / mask_size).b;
	vec3 col = mix(shallow, deep, smoothstep(0.55, 0.95, inside));
	col *= mix(0.88, 1.12, smoothstep(0.45, 0.55, a));
	float edge = smoothstep(0.78, 0.5, inside + (b - 0.5) * 0.3);
	col = mix(col, foam, edge * 0.6);
	float glint = smoothstep(0.8, 0.86, b) * smoothstep(0.4, 0.7, a);
	col = mix(col, foam * 1.2, glint * 0.75);
	ALBEDO = col;
	ALPHA = 0.94;
}
