shader_type spatial;
// Vertex-coloured plants (Flora). COLOR.rgb is the colour, COLOR.a how far the wind moves it.
render_mode cull_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float wind = 1.0;
uniform float glow = 0.0;

varying vec3 leaf;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	// Vertex colours arrive as sRGB.
	leaf = pow(COLOR.rgb, vec3(2.2)) * mix(0.8, 1.2, seed);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + w.x * 0.35 + w.z * 0.25) + 0.5 * sin(TIME * 2.7 + w.x * 1.3 + seed * 6.0);
	vec3 push = vec3(0.10, 0.0, 0.06) * gust * wind * COLOR.a;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * push);
}

void fragment() {
	ALBEDO = leaf * tint;
	EMISSION = leaf * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	// Wrapped, three-step light: the shaded side of a crown keeps its colour.
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0);
	float stepped = max(floor(wrap * 3.0 + 0.4) / 3.0, 0.2);
	DIFFUSE_LIGHT += stepped * LIGHT_COLOR / PI * ATTENUATION;
}
