uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool facial = false;
uniform float vibrance : hint_range(0.0, 1.0) = 0.80;
// Local indirect RGB, linear. Zero weight preserves the original daylight
// response for detached races and for models outside the academy viewport.
uniform vec4 runner_light = vec4(0.0);
uniform sampler2D fabric_mask : hint_default_black, filter_nearest, repeat_disable;
uniform vec2 garment_weather = vec2(0.0);
uniform float strand_water = 0.0;
uniform bool per_vertex_mask = false;
varying float fabric;

void vertex() {
	fabric = 0.;
	if (garment_weather.x + garment_weather.y > 0. && per_vertex_mask) {
		fabric = texelFetch(fabric_mask, ivec2(VERTEX_ID % 256, VERTEX_ID / 256), 0).r;
	} else if (garment_weather.x + garment_weather.y > 0.) {
		// Match skinning without a CPU mesh readback or a second mesh.
		ivec4 bone = min(ivec4(BONE_INDICES), ivec4(textureSize(fabric_mask, 0).x - 1));
		vec4 coverage = vec4(texelFetch(fabric_mask, ivec2(bone.x, 0), 0).r,
				texelFetch(fabric_mask, ivec2(bone.y, 0), 0).r,
				texelFetch(fabric_mask, ivec2(bone.z, 0), 0).r,
				texelFetch(fabric_mask, ivec2(bone.w, 0), 0).r);
		fabric = dot(coverage, BONE_WEIGHTS);
	}
}

void fragment() {
	vec4 base = texture(atlas, UV) * tint;
#ifdef CHARACTER_ALPHA
	ALPHA = base.a;
#endif
	if (!FRONT_FACING) NORMAL = -NORMAL;

	// AgX compresses the bright pastels. Preserve the strongest channel
	// and back off for dark hair and colours that are already saturated.
	float peak = max(max(base.r, base.g), base.b);
	vec3 relative = base.rgb / max(peak, 0.001);
	float saturation = 1.0 - min(min(relative.r, relative.g), relative.b);
	float boost = vibrance * smoothstep(0.10, 0.76, peak) * (1.0 - smoothstep(0.46, 0.93, saturation));
	ALBEDO = base.rgb * mix(vec3(1.0), relative, boost);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (fabric > 0.) {
		float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
		float water = fabric * garment_weather.x;
		float dusting = fabric * garment_weather.y * smoothstep(.40,.95,up);
		ALBEDO = mix(ALBEDO * (1.-.32*water), vec3(.79,.87,.96), .72*dusting);
		ROUGHNESS -= .51 * water * (1.-dusting);
	} else if (strand_water > 0.) {
		// Keep the painted highlights and opacity of the fringe.
		ALBEDO *= 1. - .20 * strand_water;
		ROUGHNESS -= .62 * strand_water;
	}

	// Fade out the painted daylight lifts together, including hair edges.
	// In the evening the face is lit by its surroundings.
	EMISSION = ALBEDO * (facial ? vec3(0.45, 0.33, 0.32) : vec3(0.17, 0.13, 0.15));
	float edge = 1.0 - smoothstep(0.0, 0.46, abs(dot(NORMAL, VIEW)));
	if (!facial) {
		EMISSION += (1.0 - peak) * (0.011 + 0.027 * edge) * vec3(1.0, 0.91, 1.05);
	}
	float fill = facial ? 1.32 : .89 + .18 * edge;
	if (runner_light.a > 0. && !facial) {
		// A grazing sheen in the darkest strands reflects the actual
		// incident light. It contributes nothing in an unlit scene.
		float strands = (1.0 - smoothstep(.008, .16, peak)) * runner_light.a;
		float shade = 1. - smoothstep(.06, .23, runner_light.g);
		ALBEDO += vec3(.84, .91, 1.) * strands * (.022 + .025 * shade + .07 * edge);
		fill += strands * shade * (1.38 + 1.6 * edge);
	}
	EMISSION *= 1.0 - runner_light.a;
	IRRADIANCE = vec4(runner_light.rgb * fill, runner_light.a);
}

void light() {
	// Blend a soft toon transition with the curved surface's diffuse response.
	float cosine = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.16, 0.30, cosine);
	float diffuse = mix(max(cosine, 0.0), band, 0.47);
	float response = 0.04 + (facial ? 0.17 : 0.56) * diffuse;
	vec3 direct = LIGHT_COLOR * ATTENUATION * response / PI;
	if (runner_light.a > 0.0) {
		// Preserve the light's hue and soft shadow. Roll off only the
		// intense centre of a local beam, leaving moonlight directional.
		vec3 incident = LIGHT_COLOR * ATTENUATION / PI;
		float peak = max(incident.r, max(incident.g, incident.b));
		float wrap = facial ? .14 + .43 * diffuse : .038 + .50 * diffuse;
		if (!LIGHT_IS_DIRECTIONAL) {
			wrap = (facial ? .19 + .65 * diffuse : .052 + .60 * diffuse) / (1. + 1.08 * peak);
		}
		direct = mix(direct, incident * wrap, runner_light.a);
	}
	DIFFUSE_LIGHT += direct;
	if (fabric * garment_weather.x > 0.) {
		// Broad, light-dependent highlights keep the painted cloth legible.
		float sheen = pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))), 24.);
		SPECULAR_LIGHT += direct * sheen * (.42*fabric*garment_weather.x);
	} else if (strand_water > 0.) {
		float sheen = pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))), 36.);
		SPECULAR_LIGHT += direct * sheen * (.54 * strand_water);
	}
}
