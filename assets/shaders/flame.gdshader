shader_type spatial;
// A campfire flame drawn in flat toon bands on an upright quad that turns to the camera.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec3 outer : source_color = vec3(0.78, 0.13, 0.05);
uniform vec3 mid : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 inner : source_color = vec3(1.0, 0.74, 0.2);
uniform vec3 core : source_color = vec3(1.0, 0.95, 0.68);
uniform float seed = 0.0;
uniform float speed = 1.0;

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
	// Turns about Y only, so the flame stays upright.
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	to = normalize(vec3(to.x, 0.0, to.z) + vec3(0.0, 0.0, 0.0001));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	mat4 m = mat4(vec4(side * sx, 0.0), vec4(0.0, sy, 0.0, 0.0), vec4(to, 0.0), vec4(at, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float up = 1.0 - UV.y; // 0 at the logs, 1 at the top
	float t = TIME * speed + seed * 17.0;
	float x = (UV.x - 0.5) * 2.0;
	// The tongue bends more the higher it gets.
	x += (vnoise(vec2(seed * 9.0, up * 1.7 - t * 1.5)) - 0.5) * 0.85 * up;
	x += (vnoise(vec2(x * 2.0 + seed, up * 5.0 - t * 3.6)) - 0.5) * 0.34 * smoothstep(0.05, 0.5, up);
	float lick = vnoise(vec2(x * 2.6 + seed * 5.0, up * 2.2 - t * 2.3));
	float w = 0.66 * pow(max(1.0 - up, 0.0), 0.72) * smoothstep(-0.14, 0.2, up);
	float f = 1.0 - abs(x) / max(w, 0.001);
	f -= (lick - 0.32) * 1.35 * smoothstep(0.12, 0.95, up);
	if (f < 0.0) {
		discard;
	}
	float heat = f - up * 0.42;
	vec3 col = outer;
	col = mix(col, mid, step(0.1, heat));
	col = mix(col, inner, step(0.31, heat));
	col = mix(col, core, step(0.56, heat));
	ALBEDO = col;
	ALPHA = 1.0;
}
