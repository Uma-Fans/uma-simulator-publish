// The height fields share the bake's plan center and width in metres.
uniform sampler2D roof_height : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D sun_height : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D inner_sun : filter_nearest, repeat_disable, hint_default_black;
uniform float inner_span;
uniform vec3 map_frame;
uniform vec2 sun_slope;
uniform float shadow_range;
uniform float baked_sun = 1.;

// Bilinearly interpolate binary comparisons before filtering the penumbra.
// This keeps the edge stable when a footstep moves the camera by a texel.
float shadow_filter(sampler2D heights, vec2 uv, float y, float bias) {
	vec2 size = vec2(textureSize(heights, 0));
	vec2 cell = uv * size;
	vec2 f = fract(cell);
	vec2 start = (floor(cell) + .5) / size;
	vec3 u = vec3(1. - f.x, 1., f.x);
	vec3 v = vec3(1. - f.y, 1., f.y);
	float value = 0.;
	for (int i = 0; i < 3; i++) {
		for (int j = 0; j < 3; j++) {
			float height = textureLod(heights, start + vec2(float(i)-1., float(j)-1.) / size, 0.).r * 64.;
			value += u[i] * v[j] * smoothstep(y + bias, y + 2.*bias, height);
		}
	}
	return value * .25;
}

vec3 cover_and_shadow(float distance_to_eye, vec3 normal) {
	if (!use_site_maps) { return vec3(0.); }
	vec2 plane = vec2(world_point.x, -world_point.y) - map_frame.xy;
	float y = world_point.z;
	float roof = textureLod(roof_height, plane / map_frame.z + 0.5, 0.0).r * 64.0;
	float covered = smoothstep(.35, 1.65, roof - y);
	float far = smoothstep(shadow_range * .8, shadow_range, distance_to_eye);
	float front = 0.;
	if (far > 0. && baked_sun > 0.) {
		vec3 sun = normalize(vec3(-sun_slope.x, 1., -sun_slope.y));
		front = dot(normal, sun);
	}
	// Back faces have zero baked weight. Keep their roof and moon terms.
	float shade = 0.;
	if (front > 0.) {
		vec2 ray = plane + y * sun_slope;
		vec2 uv = ray / inner_span;
		float edge = smoothstep(.465, .497, max(abs(uv.x),abs(uv.y)));
		float bias = .083 / max(.28,front);
		if (edge < 1.) {
			shade = shadow_filter(inner_sun, uv + .5, y, bias);
		}
		if (edge > 0.) {
			shade = mix(shade, shadow_filter(sun_height, ray / map_frame.z + .5, y, 3. * bias), edge);
		}
		shade *= smoothstep(.0, .18, front);
		// Godot multiplies our visibility by the fading live sun shadow.
		// Divide out the estimated remaining visibility so the two
		// occlusions add through the overlap. Keep a small floor at full cover.
		float live_visibility = 1. - .98 * shade * (1. - far);
		shade *= far / live_visibility;
	}
	// A roof footprint is not a cast moon shadow. At night the moving
	// key casts real shadows and the probe field supplies distant shelter.
	float overhead = .80 * covered * far * (1. - campus_light.a);
	return vec3(covered, mix(overhead, shade, baked_sun), roof);
}

#include "res://game/main/rendering/shaders/includes/weather/weather.gdshaderinc"
