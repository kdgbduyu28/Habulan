// Recolours a KayKit model: albedo texture x tint, plus a hit-flash / elite glow.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float emission_boost : hint_range(0.0, 4.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * tint.rgb;
	ALBEDO = mix(base, vec3(1.0), flash);
	EMISSION = emission_color.rgb * emission_boost * 0.25 + vec3(flash) * 0.6;
	ROUGHNESS = 0.9;
}
