shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform bool flakes;
uniform vec2 wind;
uniform vec3 observer_speed;
uniform float daylight;
uniform bool temporal;
varying flat float impact;
varying flat float opacity;
varying flat float variation;
varying flat float seed;
varying vec2 shape;

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	float d = length(center);
	variation = INSTANCE_CUSTOM.x;
	impact = INSTANCE_CUSTOM.w;
	seed = fract(INSTANCE_CUSTOM.z * 2.37);
	opacity = COLOR.a * smoothstep(.36, 1.15, d);
	vec2 xy = VERTEX.xy;
	shape = xy * 2.;
	if (opacity <= .001) {
		// Collapse particles hidden below a roof before rasterization.
		opacity = 0.;
	} else if (flakes) {
		float a = INSTANCE_CUSTOM.z;
		float c = cos(a);
		float s = sin(a);
		float diameter = mix(.014, .051, variation);
		float pixels = max(diameter, d * .0038);
		opacity *= sqrt(diameter / pixels);
		xy *= vec2(pixels, pixels * (.70 + .27 * sin(a * 1.5)));
		center.xy += mat2(vec2(c, s), vec2(-s, c)) * xy;
	} else if (impact > 0.) {
		// Keep the bottom edge at the point of impact. The spray rises
		// and falls in place. COLOR.r scales spray on damp stone.
		center.xy += vec2(xy.x, xy.y + .5) * vec2(.105, .053) * (.65 + .55 * seed) * COLOR.r;
		opacity *= 1. - smoothstep(4., 10., d);
	} else {
		// Preserve the vertical fall in a fast follow camera. The actual
		// motion still uses the full world-space velocity.
		vec3 fall = vec3(wind.x, 0., wind.y) * (1.07 - .32 * variation);
		fall.y = -mix(6., 10.2, variation);
		vec3 speed = mat3(VIEW_MATRIX) * (fall - observer_speed / (1. + .15 * length(observer_speed)));
		float depth = max(-center.z, .05);
		vec2 streak = speed.xy + center.xy * (speed.z / depth);
		float rate = max(length(streak), .01);
		vec2 axis = streak / rate;
		// Limit the projected exposure at the lens. Keep a subpixel core
		// and soften the unresolved drops instead of widening them.
		float screen = 2. * depth / abs(PROJECTION_MATRIX[1][1]);
		float width = clamp(mix(.002, .005, variation), screen * .00295, screen * .0037);
		float trail = min(rate * (.007 + .006 * seed), screen * (.023 + .014 * variation));
		opacity *= smoothstep(.85, 2.2, depth) * min(1., .017 / width);
		center.xy += xy.x * width * vec2(-axis.y, axis.x) + xy.y * axis * max(trail, width);
	}
	VERTEX = center;
}

// A brief crown breaks into beads with different launch angles and speeds.
float spray(vec2 p, float age, float side, float height, float radius) {
	// Lower beads fall back sooner. The quad already maps equal distances
	// in p to equal world lengths, so only slightly stretch the fast beads.
	age *= 1. + .76 * (.8 - height);
	float lift = 4. * height * age * (1. - age);
	vec2 offset = (p - vec2(side * age, lift)) * vec2(1., .83);
	return (1. - smoothstep(.0, radius, length(offset))) * (1. - smoothstep(.55, .98, age));
}

void fragment() {
	float alpha = opacity;
	vec3 tint = mix(vec3(.23,.30,.41), vec3(1.26, 1.38, 1.54), daylight);
	if (flakes) {
		vec2 q = UV * 2. - 1.;
		float r = length(q) + .07 * cos(6. * atan(q.y, q.x + .00001));
		alpha *= (1. - smoothstep(.40, 1., r)) * (.72 + .20 * variation);
	} else if (impact > 0.) {
		vec2 p = vec2(shape.x, shape.y * .5 + .5);
		float rim = length(p * vec2(.64, 1.6)) - (.054 + .55 * impact);
		float crown = (1. - smoothstep(.0, .14, abs(rim))) * (1. - smoothstep(.0, .36, impact));
		float beads = spray(p, impact, -.88 + .35 * seed, .16 + .43 * variation, .054 + .038 * seed)
				+ spray(p, impact, .46 + .41 * variation, .55 - .36 * seed, .082 - .026 * variation)
				+ spray(p, impact, .40 * seed - .23, .42 + .38 * seed, .063) * variation;
		alpha *= .27 * crown + .39 * min(1., beads) * smoothstep(.0, .1, impact);
	} else {
		// Positive Y points down the fall vector. A rounded bright head
		// trails into a much fainter exposure, without a sharp white tip.
		float t = shape.y * .5 + .5;
		float core = exp2(-3.6 * shape.x * shape.x);
		float wake = smoothstep(.0, .72, t) * (1. - smoothstep(.76, .98, t));
		float head = 1. - smoothstep(.15, 1., length(vec2(shape.x, (t - .81) * 5.5)));
		alpha *= (.45 * core * wake + .39 * head) * (.43 + .41 * variation);
		// Temporal filtering averages narrow, fast-moving highlights.
		tint *= temporal ? 1.47 : .78;
	}
	ALBEDO = tint;
	ALPHA = alpha;
}
