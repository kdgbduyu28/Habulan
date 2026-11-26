shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform int bands = 3;
uniform float rim_strength = 0.25;

void fragment() {
	ALBEDO = albedo.rgb;
	EMISSION = emission.rgb;
}

void light() {
	float n_bands = float(max(bands, 1));
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float stepped = floor(ndotl * n_bands) / n_bands;
	stepped = max(stepped, 0.25);
	DIFFUSE_LIGHT += stepped * LIGHT_COLOR / PI * ATTENUATION;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim = step(0.6, rim);
	DIFFUSE_LIGHT += rim * rim_strength * LIGHT_COLOR / PI * ATTENUATION * ndotl;
}
