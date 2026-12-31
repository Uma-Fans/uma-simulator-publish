// UV.y measures metres along the walk. Keep depth testing so walls occlude the trail.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform float travelled = 0.0;
instance uniform float opacity = 1.0;

void fragment() {
	float forward = UV.y - travelled;
	float x = abs(UV.x * 2.0 - 1.0);
	float light = 0.76 + 0.24 * sin(UV.y * 1.5 - TIME * 3.4);
	float halo = 1.0 - smoothstep(0.32, 0.98, x);
	float core = 1.0 - smoothstep(0.10, 0.46, x);
	float edge = 1.0 - smoothstep(0.014, 0.080, abs(x - 0.48));
	float phase = UV.y + x * 0.63 - TIME * 2.2;
	float aa = clamp(fwidth(phase), 0.02, 0.26);
	float stroke = abs(mod(phase + 1.04, 2.08) - 1.04);
	float arrow = (1.0 - smoothstep(0.10, 0.14 + aa, stroke)) * (1.0 - smoothstep(0.51, 0.61, x));
	vec3 grass = vec3(0.038, 0.86, 0.025);
	vec3 gold = vec3(1.45, 0.70, 0.016);
	vec3 sun = vec3(3.2, 2.7, 1.25);
	vec3 color = mix(grass, gold, core);
	color += vec3(0.62, 1.34, 0.24) * edge * light;
	ALBEDO = mix(color, sun, arrow);
	float mask = smoothstep(1.20, 1.65, forward) * (1.0 - smoothstep(32.0, 58.0, forward));
	ALPHA = opacity * mask * clamp(halo * (0.37 + 0.35 * light) + 0.18 * core + 0.38 * edge + arrow, 0.0, 0.98);
}
