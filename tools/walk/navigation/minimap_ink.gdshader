// Draw relief, roof rims and soft cast shadows at map scale, without time-of-day lighting.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D survey : filter_nearest, repeat_disable;
uniform sampler2D inks : filter_nearest, repeat_disable;
uniform vec2 center;
uniform float span;
uniform vec4 lane;

float elevation(vec2 uv) {
	return texture(survey, uv).g * 128.0 - 12.0;
}

void fragment() {
	vec2 p = center + (UV - 0.5) * span;
	vec2 d = vec2(1.0 / span, 0.0);
	vec3 raw = texture(survey, UV).rgb;
	vec4 ink = texelFetch(inks, ivec2(int(round(raw.r * 1024.0)), 0), 0);
	vec3 col = ink.rgb;
	float h = raw.g * 128.0 - 12.0;
	bool crown = abs(ink.a - 0.4) < 0.05;
	bool water = abs(ink.a - 0.2) < 0.05;
	bool roof = abs(ink.a - 0.8) < 0.05 || (h > 3.6 && !water && !crown);
	if (h < -8.0) {
		col = vec3(0.77, 0.91, 0.64);
	} else if (crown) {
		float foliage = sin(p.x * 1.5 + sin(p.y * 1.8)) * cos(p.y * 2.5) * 0.055;
		col = mix(vec3(0.20, 0.58, 0.38), vec3(0.68, 0.87, 0.35),
			clamp((h - 3.5) * 0.08 + foliage + 0.18 * raw.b, 0.0, 1.0));
	} else if (water) {
		col += 0.038 * cos(p.y * 4.0 + 0.8 * sin(p.x * 2.1));
	} else if (roof) {
		if (abs(ink.a - 0.8) >= 0.05) {
			col = vec3(0.54, 0.71, 0.82);
		}
		vec2 seam = abs(fract(p / 2.4) - 0.5);
		col *= 0.73 + raw.b * 0.31 + 0.08 * step(0.45, max(seam.x, seam.y));
	} else if (abs(ink.a - 0.7) < 0.05) {
		// Join the thin football markings at the final map scale.
		for (int i = -2; i <= 2; i++) {
			for (int j = -2; j <= 2; j++) {
				float id = texture(survey, UV + vec2(float(i), float(j)) / vec2(textureSize(survey, 0))).r * 1024.0;
				if (abs(id - 1022.0) < 0.5) {
					col = vec3(1.0, 1.0, 0.97);
				}
			}
		}
	} else if (ink.a > 0.55 && ink.a < 0.65) {
		col += 0.014 * sin(p.x * 0.41) * cos(p.y * 0.35);
	} else {
		vec2 flags = abs(fract(p / 2.6) - 0.5);
		col *= 1.0 - 0.044 * step(0.46, max(flags.x, flags.y));
	}
	float dark = 0.0;
	float light = 0.0;
	float shade = 0.0;
	for (int i = 1; i <= 8; i++) {
		float s = float(i) * 0.32;
		shade += smoothstep(s * 2.8, s * 3.8, elevation(UV - (d.xy * 0.75 + d.yx) * s) - h) * 0.125;
	}
	for (int i = 0; i < 4; i++) {
		vec2 offset = vec2(cos(float(i) * 1.570796), sin(float(i) * 1.570796)) / span;
		float other = elevation(UV + offset * 0.44);
		dark = max(dark, smoothstep(0.26, 1.12, other - h));
		light = max(light, smoothstep(0.5, 1.25, h - other));
	}
	col *= 1.0 - vec3(0.30, 0.24, 0.12) * shade;
	col = mix(col, vec3(0.20, 0.38, 0.37), dark * (crown ? 0.12 : 0.42));
	col = mix(col, vec3(1.0, 0.99, 0.92), light * (crown ? 0.06 : 0.68));
	// Highlight the coping stones of the 9.2 m circular reflecting pool.
	float rim = length(p - vec2(0.0, -87.0));
	if (abs(rim - 4.6) < 0.33) {
		col = vec3(0.34, 0.68, 0.73);
	} else if (abs(rim - 3.92) < 0.32 || abs(rim - 1.24) < 0.26) {
		col = vec3(0.98, 1.0, 1.0);
	}
	// Delineate the actual timed straight on the turf between its runtime posts.
	vec2 track = p - lane.xy;
	if (track.x >= 0.0 && track.x <= lane.z && abs(track.y) <= lane.w) {
		float paint = max(step(lane.w - 0.34, abs(track.y)), 1.0 - step(0.14, abs(track.y)));
		paint = max(paint, step(0.486, abs(fract(track.x * 4.0 / lane.z) - 0.5)));
		col = mix(vec3(0.98, 0.57, 0.38), vec3(1.0, 0.99, 0.93), paint);
	}
	COLOR = vec4(col, 1.0);
}
