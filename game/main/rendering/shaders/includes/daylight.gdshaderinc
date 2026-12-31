// The 32 horizontal planes are 75 cm apart, centered on each sampling cell.
// The probe lattice stores twice the bounced irradiance and the cosine-weighted
// view of the upper sky. Godot positions are X east, Y up, Z south.
uniform sampler2DArray site_indirect : filter_linear, repeat_disable;
// Reused meshes on a racecourse have no correspondence to the school's
// baked world coordinates. Their surface scans and object UVs still apply.
uniform bool use_site_maps = true;
// Linear daylight multiplier and the fraction of artificial night lighting.
// Defaults keep the offline bakes in the original afternoon light.
uniform vec4 campus_light = vec4(1., 1., 1., 0.);
uniform vec2 weather_wind = vec2(0.);

// Blend from the photographed afternoon's light breeze into storm gusts.
// The optional wind uses Godot's horizontal X/Z coordinates.
vec3 foliage_wind(float lift) {
	float amount = smoothstep(.0, 1.4, length(weather_wind));
	vec2 gust = weather_wind * .65;
	vec2 breeze = mix(vec2(1., .33), gust, amount);
	return vec3(breeze.x, lift, breeze.y);
}
// InteriorLight packs the floor plan and ceiling height at 2 texels/m.
uniform sampler2D lit_rooms : filter_linear, repeat_disable, hint_default_black;

float room_at(vec3 point, bool include_unlit) {
	vec2 uv = (point.xz + vec2(192., 272.)) / 512.;
	vec4 plan = textureLod(lit_rooms, uv, 0.);
	vec2 room = include_unlit && plan.b > 0. ? plan.ba : plan.rg;
	float ceiling = room.g * 24. / max(.001, room.r);
	return room.r * smoothstep(-.18, .38, ceiling - point.y);
}

float room_at(vec3 point) {
	return room_at(point, false);
}

vec2 ground_uv(vec3 p) {
	return (vec2(p.x, -p.y) + vec2(192.0, 272.0)) / 384.0;
}

vec4 sky_access(vec3 p, vec3 n, float covered) {
	vec2 uv = ground_uv(p);
	float y = p.z;
	// Outside the campus the street grid still gets the original overhead
	// visibility and a cool sky with warm reflected ground.
	float extent = max(max(abs(uv.x - .5), abs(uv.y - .5)) * 2.0, y / 24.0);
	vec4 outside = mix(vec4(.19,.175,.15, .96), vec4(.105,.096,.086,.23), covered);
	if (!use_site_maps || extent >= 1.0) {
		return outside;
	}
	uv += n.xz * (.29 / 384.0);
	float level = clamp((y + n.y * .32) / .75 - .5, 0.0, 31.0);
	vec4 a = textureLod(site_indirect, vec3(uv, floor(level)), 0.0);
	vec4 b = textureLod(site_indirect, vec3(uv, min(31.0, floor(level)+1.0)), 0.0);
	return mix(mix(a, b, fract(level)), outside, smoothstep(.956, 1.0, extent));
}

vec3 irradiance_at(vec4 ambient, vec3 normal) {
	float up = normal.y * .5 + .5;
	// Cool open sky, warm reflected sunlight and the baked interior lamps.
	vec3 sky = vec3(.188, .238, .307) * ambient.a * (.22 + .78 * up);
	vec3 bounce = .5 * mix(vec3(dot(ambient.rgb, vec3(.23,.67,.10))), ambient.rgb, .70);
	// The ray bake treats a leaf as solid. Return a little transmitted
	// daylight to deep outdoor shade, leaving sealed rooms unchanged.
	float filtered = smoothstep(.024,.125,ambient.a) * (1.-smoothstep(.19,.54,ambient.a));
	vec3 canopy = vec3(.046,.055,.048)*filtered*(1.-smoothstep(.1,.28,ambient.g));
	vec3 base = (sky + canopy + vec3(.045,.044,.046)) * campus_light.rgb;
	bounce *= 1.33 - .68 * up;
	if (campus_light.a <= 0.) { return base + bounce * campus_light.rgb; }
	// Test the side of a wall that actually faces the light. Shaded paths
	// keep a cool open-sky floor, even underneath a roof or dense foliage.
	float room = 0.;
#ifdef LIT_INTERIORS
	room = room_at(vec3(world_point.x, world_point.z, -world_point.y) + normal * .48) * campus_light.a;
#endif
	vec3 indirect = mix(campus_light.rgb, vec3(.83, .74, .63), room);
	vec3 lamplight = vec3(.17, .136, .103) * room * (.72 + .28 * up);
	vec3 skylight = vec3(.022, .028, .042) * (campus_light.a - room) * (.74 + .26 * up);
	return base + bounce * indirect + lamplight + skylight;
}
