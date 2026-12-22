shader_type spatial;
// Every natural surface of a forest level: grass, worn paths, forest litter, wet banks, and
// rock wherever the surface is steep. `mask` has one texel per grid cell:
// R path, G forest edge, B water, A village yard.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 mask_size = vec2(100.0, 100.0); // level size in metres
// World position of the grid's corner (levels start at 0, 0; the lobby's camp does not).
uniform vec2 mask_origin = vec2(0.0, 0.0);
uniform vec3 grass_a : source_color = vec3(0.16, 0.27, 0.18);
uniform vec3 grass_b : source_color = vec3(0.22, 0.35, 0.2);
uniform vec3 dirt : source_color = vec3(0.4, 0.31, 0.22);
uniform vec3 litter : source_color = vec3(0.23, 0.2, 0.15);
uniform vec3 mud : source_color = vec3(0.2, 0.18, 0.17);
uniform vec3 rock_a : source_color = vec3(0.3, 0.3, 0.34);
uniform vec3 rock_b : source_color = vec3(0.21, 0.21, 0.26);
// 1 for the flat walkable ground (its jittered facets would band), lower for hills.
uniform float flatten : hint_range(0.0, 1.0) = 1.0;

varying vec3 wp;
varying vec3 wn;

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
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 p = wp.xz;
	float big = vnoise(p * 0.23);
	float med = vnoise(p * 0.9 + 13.0);
	float fine = vnoise(p * 3.7 + 5.0);
	// Low noise bends the trails, high noise frays their edges.
	vec2 warp = (vec2(big, vnoise(p * 0.23 + 40.0)) - 0.5) * 1.5
			+ (vec2(med, vnoise(p * 0.9 + 70.0)) - 0.5) * 0.9;
	vec4 m = texture(mask, (p - mask_origin + warp) / mask_size);

	vec3 col = mix(grass_a, grass_b, smoothstep(0.42, 0.5, big * 0.6 + med * 0.4));
	col *= mix(0.9, 1.08, step(0.55, fine));
	float under = m.g + (med - 0.5) * 0.7;
	col = mix(col, litter * mix(0.85, 1.12, step(0.5, fine)), smoothstep(0.5, 0.62, under) * 0.8);
	float yard = smoothstep(0.42, 0.52, m.a + (med - 0.5) * 0.6);
	float trail = smoothstep(0.36, 0.46, m.r + (fine - 0.5) * 0.22);
	float worn = max(trail, yard * 0.8);
	vec3 soil = dirt * mix(0.84, 1.1, step(0.5, med)) * mix(0.92, 1.05, step(0.6, fine));
	// A darker rim where grass overhangs the trail.
	float rim = smoothstep(0.24, 0.36, m.r + (fine - 0.5) * 0.22) - trail;
	col = mix(col, soil, worn);
	col *= 1.0 - 0.22 * rim;
	float wet = smoothstep(0.12, 0.3, m.b + (med - 0.5) * 0.18);
	col = mix(col, mud, wet);

	float steep = 1.0 - smoothstep(0.55, 0.72, n.y);
	float side = dot(p, vec2(0.7, 0.71));
	float strata = vnoise(vec2(side * 0.5, wp.y * 2.3)) * 0.65 + vnoise(vec2(side * 2.2, wp.y * 5.0)) * 0.35;
	vec3 rock = mix(rock_b, rock_a, smoothstep(0.4, 0.5, strata));
	rock = mix(rock, rock_a * 1.18, smoothstep(0.7, 0.74, strata));
	// Moss creeps down from the top edges.
	rock = mix(rock, grass_a, smoothstep(0.62, 0.7, vnoise(vec2(side * 1.3, wp.y * 0.8) + 21.0)) * 0.7);
	col = mix(col, rock, steep);

	vec3 flat_n = normalize(mix(n, vec3(0.0, 1.0, 0.0), flatten * (1.0 - steep)));
	NORMAL = normalize((VIEW_MATRIX * vec4(flat_n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float stepped = max(floor(ndotl * 4.0 + 0.35) / 4.0, 0.18);
	// Lamps keep a soft falloff; hard bands on wide ground read as stains.
	DIFFUSE_LIGHT += (LIGHT_IS_DIRECTIONAL ? stepped : ndotl) * LIGHT_COLOR / PI * ATTENUATION;
}
