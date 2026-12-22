shader_type spatial;
// The night sky on a sphere that follows the camera: gradient, stars, a big moon, drifting
// clouds and two ridges of mountains with one volcano cone. One draw call, no textures.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;

uniform vec3 zenith : source_color = vec3(0.05, 0.07, 0.2);
uniform vec3 mid : source_color = vec3(0.12, 0.17, 0.35);
uniform vec3 horizon : source_color = vec3(0.3, 0.4, 0.6);
uniform vec3 mountain : source_color = vec3(0.08, 0.1, 0.2);
uniform vec3 cloud : source_color = vec3(0.3, 0.35, 0.5);
uniform vec3 moon_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 moon_dir = vec3(1.0, 0.35, 0.0);
uniform float moon_size = 0.085;
uniform float stars = 1.0;
uniform float cloud_cover = 0.45;
uniform float volcano_yaw = 0.6;

const float RADIUS = 300.0;
varying vec3 dir;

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
	dir = normalize(VERTEX);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + dir * RADIUS, 1.0);
}

float ridge(vec2 around, float scale, float low, float high) {
	float n = vnoise(around * scale + 7.0) * 0.6 + vnoise(around * scale * 2.7 + 3.0) * 0.28
			+ vnoise(around * scale * 7.0) * 0.12;
	return mix(low, high, n);
}

void fragment() {
	vec3 d = normalize(dir);
	float up = max(d.y, 0.0);
	vec3 col = mix(horizon, mid, smoothstep(0.02, 0.24, up));
	col = mix(col, zenith, smoothstep(0.2, 0.75, up));

	// Stars: one jittered point per cell of the sky's top projection, twinkling.
	vec2 sp = d.xz / (0.35 + up) * 26.0;
	vec2 cell = floor(sp);
	float r = hash(cell);
	vec2 at = vec2(hash(cell + 3.1), hash(cell + 9.7)) * 0.7 + 0.15;
	float star = smoothstep(0.075 + 0.05 * r, 0.0, length(fract(sp) - at)) * step(0.62, r);
	star *= 0.65 + 0.35 * sin(TIME * (1.0 + 2.0 * r) + r * 40.0);
	col += vec3(0.85, 0.9, 1.0) * star * stars * smoothstep(0.06, 0.3, up);

	// Moon with a halo and a few darker seas.
	vec3 m = normalize(moon_dir);
	float md = distance(d, m);
	col += moon_color * (0.34 * exp(-md * 7.0) + 0.10 * exp(-md * 2.2));
	vec3 mx = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
	vec3 my = cross(mx, m);
	vec2 muv = vec2(dot(d - m, mx), dot(d - m, my)) / moon_size;
	float seas = smoothstep(0.5, 0.62, vnoise(muv * 1.9 + 11.0));
	float disc = smoothstep(moon_size, moon_size * 0.96, md);
	col = mix(col, moon_color * (1.0 - 0.16 * seas), disc);

	// Clouds: two flat tones, lit where they pass near the moon.
	vec2 cp = d.xz / (up + 0.16) * 1.1 + vec2(TIME * 0.006, TIME * 0.0025);
	float n = vnoise(cp) * 0.55 + vnoise(cp * 2.1 + 5.0) * 0.3 + vnoise(cp * 4.7 + 9.0) * 0.15;
	float body = smoothstep(1.0 - cloud_cover, 1.05 - cloud_cover, n);
	float core = smoothstep(1.09 - cloud_cover, 1.13 - cloud_cover, n);
	vec3 lit = mix(cloud, moon_color, 0.5 * exp(-md * 3.0));
	vec3 cc = mix(lit, cloud * 0.72, core);
	col = mix(col, cc, body * 0.72 * smoothstep(0.03, 0.16, up));

	// Mountains: a hazy far ridge with the volcano, a darker near ridge.
	vec2 around = normalize(d.xz + vec2(0.00001));
	float far_h = ridge(around, 3.1, 0.015, 0.115);
	float off = abs(atan(sin(atan(d.x, -d.z) - volcano_yaw), cos(atan(d.x, -d.z) - volcano_yaw)));
	far_h = max(far_h, 0.235 * exp(-off * 4.6) - 0.012 - 0.02 * smoothstep(0.03, 0.0, off));
	col = mix(col, mix(horizon, mountain, 0.45), smoothstep(far_h + 0.002, far_h - 0.002, d.y));
	float near_h = ridge(around + 4.0, 5.3, -0.01, 0.07);
	col = mix(col, mix(horizon, mountain, 0.75), smoothstep(near_h + 0.002, near_h - 0.002, d.y));
	// Haze where the ridges meet the ground, the fog's own colour.
	col = mix(col, horizon, smoothstep(0.03, -0.03, d.y) * 0.85);
	ALBEDO = col;
}
