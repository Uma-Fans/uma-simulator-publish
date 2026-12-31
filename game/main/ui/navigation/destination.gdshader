shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform bool upright = false;

void vertex() {
	if (upright) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 across = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(across, 0.0), vec4(up, 0.0),
			vec4(cross(across, up), 0.0), MODEL_MATRIX[3]);
	}
}

void fragment() {
	float beat = 0.5 + 0.5 * sin(3.6 * TIME);
	vec3 sun = vec3(2.5, 1.66, 0.12);
	vec3 green = vec3(0.56, 1.42, 0.08);
	if (upright) {
		float side = abs(UV.x - 0.5) * 2.0;
		float column = pow(1.0 - side, 2.5) * smoothstep(0.0, 0.9, UV.y);
		vec2 q = abs(vec2(UV.x - 0.5, (UV.y - 0.45 + beat * 0.045) * 1.94));
		float star = sqrt(q.x * 1.45) + sqrt(q.y);
		float glow = 1.0 - smoothstep(0.22, 0.72, star);
		float icon = 1.0 - smoothstep(0.46, 0.49, star);
		ALBEDO = mix(green, sun, 0.65 + 0.35 * glow) + vec3(2.0, 2.4, 1.4) * (1.0 - smoothstep(0.31, 0.34, star));
		ALPHA = min(1.0, column * (0.6 + 0.23 * beat) + icon + glow * 0.45);
	} else {
		float r = length(UV - 0.5) * 2.0;
		float pulse = fract(TIME * 0.68);
		float ripple = (1.0 - smoothstep(0.016, 0.05, abs(r - 0.44 - pulse * 0.52))) * (1.0 - pulse);
		float band = 1.0 - smoothstep(0.014, 0.045, abs(r - 0.65));
		float halo = 1.0 - smoothstep(0.24, 0.94, r);
		ALBEDO = mix(green, sun, band + 0.35 * halo);
		ALPHA = clamp(band + 0.32 * halo + 0.95 * ripple, 0.0, 1.0);
	}
}
