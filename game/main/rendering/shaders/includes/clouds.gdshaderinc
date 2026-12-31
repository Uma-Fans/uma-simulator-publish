// Rain, falling snow, cloud opacity. Advance the offset in the controller so
// reading TIME in the sky never forces a radiance cubemap rebuild each frame.
uniform vec3 weather_sky = vec3(0.);
uniform vec2 cloud_offset = vec2(0.);
// Horizontal bearing in world XZ and a single soft intra-cloud light pulse.
uniform vec3 storm_glow = vec3(0.);

float cloud_hash(vec2 cell) {
	vec3 h = fract(cell.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(0., 1., fract(p));
	vec2 row = mix(vec2(cloud_hash(i), cloud_hash(i+vec2(0.,1.))),
			vec2(cloud_hash(i+vec2(1.,0.)), cloud_hash(i+vec2(1.))), u.x);
	return mix(row.x, row.y, u.y);
}

vec3 cloud_layer(vec3 radiance, vec3 ray, vec3 sun) {
	float cloudy = weather_sky.z;
	if (cloudy <= 0.) { return radiance; }
	// View a layer above the observer. Light at the horizon passes through
	// a longer path of fog and loses the contrast of the cloud base.
	float elevation = max(0., ray.y);
	vec2 p = 2.6 * ray.xz / (elevation + .16) - cloud_offset;
	mat2 octave = mat2(vec2(1.62, 1.29), vec2(-1.29, 1.62));
	float strata = .54 * cloud_noise(p);
	p = octave * p + vec2(4.7, 8.3);
	strata += .26 * cloud_noise(p);
	p = octave * p + cloud_offset * .48;
	strata += .14 * cloud_noise(p) + .06 * cloud_noise(octave * p);
	float light = smoothstep(-.26, .42, sun.y);
	float rim = smoothstep(-.26, 0., sun.y) * (1.-smoothstep(0.,.44, sun.y));
	float glow = pow(max(0., dot(ray, sun)), 4.);
	float horizon = pow(1.-elevation, 3.);
	float shade = mix(.55, 1.38, smoothstep(.05,.97,strata));
	vec3 sky = mix(vec3(.70,.79,.91), vec3(1.45,1.57,1.68), horizon);
	sky *= mix(shade, 1., horizon) * (1.-.25*weather_sky.x+.14*weather_sky.y);
	sky += vec3(.72,.68,.64) * glow;
	sky = mix(vec3(.027,.042,.070) * (shade+2.3*horizon), sky, light);
	sky += vec3(.37,.144,.065) * rim * (horizon+.78*glow);
	if (storm_glow.z > 0.) {
		vec3 bearing = normalize(vec3(storm_glow.x, .31, storm_glow.y));
		float patch = smoothstep(.76, .997, dot(ray, bearing));
		// Confine the glow to a cloud bank. Its radiance also reaches the
		// existing sky reflections without a new light or exposure change.
		float scatter = mix(.18, 1.14, light) * (.38 + .71 * shade);
		sky += vec3(.74,.85,1.) * patch * scatter * storm_glow.z;
	}
	// Retain some of the photographed texture until the storm closes in.
	float opacity = smoothstep(0., 1., cloudy);
	float clear = (1.-opacity) * (1.-.58*cloudy*shade);
	vec3 direct = mix(radiance, min(radiance, vec3(2.7)), smoothstep(.12,.7,cloudy));
	return mix(sky, direct, clear);
}
