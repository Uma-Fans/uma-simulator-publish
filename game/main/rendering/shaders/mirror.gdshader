shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D reflection : filter_linear, repeat_disable;
uniform vec2 extent;

void vertex() {
	UV = vec2(0.5) + VERTEX.xy * vec2(1.0, -1.0) / extent;
}

void fragment() {
	ALBEDO = texture(reflection, UV).rgb * vec3(0.89, 0.93, 0.92);
}
