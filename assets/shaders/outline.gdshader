shader_type spatial;
render_mode unshaded, cull_front;

uniform vec4 color : source_color = vec4(0.0784, 0.0627, 0.1020, 1.0);
uniform float width = 0.03;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
