// HDR cube faces from bake_windows.gd in the order +X, -X, +Y, -Y, +Z, -Z.
uniform sampler2DArray window_faces : filter_linear_mipmap, repeat_disable;
uniform vec4 window_sites[16];
uniform bool windows_ready = false;

vec3 window_sample(vec3 ray, int id, float lod) {
	vec3 absolute = abs(ray);
	float side;
	vec2 uv;
	if (absolute.x > max(absolute.y, absolute.z)) {
		side = ray.x > 0. ? 0. : 1.;
		uv = vec2(sign(ray.x)*ray.z, -ray.y) / absolute.x;
	} else if (absolute.y > absolute.z) {
		side = ray.y > 0. ? 2. : 3.;
		uv = vec2(sign(ray.y)*ray.x, -ray.z) / absolute.y;
	} else {
		side = ray.z > 0. ? 4. : 5.;
		uv = vec2(-sign(ray.z)*ray.x, -ray.y) / absolute.z;
	}
	vec3 capture = textureLod(window_faces, vec3(uv*.5+.5, float(id)*6. + side), lod).rgb;
	float indoors = campus_light.a > 0. ? room_at(window_sites[id].xyz) : 0.;
	return captured_light(capture, indoors);
}

vec4 sample_site(int id, vec3 p, vec3 ray, float roughness, float score, vec4 fallback) {
	vec4 site = window_sites[id];
	float influence = 1. - smoothstep(.87, 1.85, sqrt(score)/site.w);
	if (influence <= .0) { return fallback; }
	vec3 delta = p - site.xyz;
	// Project onto a local shell or its ground plane to preserve parallax
	// between panes as well as across a long gallery of windows.
	float radius = site.w * 1.15;
	float b = dot(delta,ray);
	float t = max(1., -b + sqrt(max(0., b*b + radius*radius - dot(delta,delta))));
	if (ray.y < -.01) { t = min(t, max(0.,p.y) / -ray.y); }
	vec3 projected = normalize(delta + ray*t);
	vec3 light = window_sample(projected, id, clamp(roughness*16., .35, 3.1));
	return mix(fallback, vec4(min(light,vec3(7.)),1.), influence);
}

vec4 window_light(vec3 ray, vec3 facing, float roughness, vec4 fallback) {
	if (!windows_ready) { return fallback; }
	vec3 p = vec3(world_point.x, world_point.z, -world_point.y);
	float best = 1e8;
	float second = 1e8;
	int id = 0;
	int next_site = 0;
	for (int i = 0; i < 16; i++) {
		vec3 delta = window_sites[i].xyz - p;
		float score = dot(delta, delta);
		// A pane separates two lighting environments. Prefer the one facing
		// the viewer, especially from the inside of a classroom.
		score += 800. * (1.-smoothstep(-2., 0., dot(delta, facing)));
		if (score < best) {
			second = best;
			next_site = id;
			best = score;
			id = i;
		} else if (score < second) {
			second = score;
			next_site = i;
		}
	}
	vec4 a = sample_site(id,p,ray,roughness,best,fallback);
	// Exchange the two local views continuously where their distances tie.
	float gap = sqrt(second)-sqrt(best);
	if (gap >= 2.) { return a; }
	vec4 b = sample_site(next_site,p,ray,roughness,second,fallback);
	return mix(a,b,.5*(1.-smoothstep(0.,2.,gap)));
}

#ifdef SCHOOL_BAYS
// Classroom desks, clear varnish and metal face the same windows as the room.
// The twelve 12 m teaching bays share their layout and the 1A HDR capture.
vec4 classroom_light(vec3 ray, float roughness, vec4 fallback) {
	if (!windows_ready || world_point.y < 121.50 || world_point.y > 133.35
			|| abs(world_point.x) < 6.4 || abs(world_point.x) > 30.4
			|| world_point.z < .10 || world_point.z > 13.61) { return fallback; }
	vec3 center = vec3(sign(world_point.x)*(abs(world_point.x) < 18.4 ? 12.4 : 24.4),
			2.265 + 4.55*floor((world_point.z-.10)/4.55), -127.425);
	vec3 p = vec3(world_point.x,world_point.z,-world_point.y)-center;
	vec3 halfsize = vec3(6.,2.155,5.925);
	vec3 t = (halfsize-sign(ray)*p)/max(abs(ray),vec3(.0001));
	float hit = max(0.,min(t.x,min(t.y,t.z)));
	vec3 sample_ray = normalize(p + ray*hit + vec3(12.4,2.265,-127.425) - window_sites[3].xyz);
	float level = clamp(7.2+log2(max(.025,roughness*roughness)),2.,5.4);
	vec3 image = window_sample(sample_ray,3,level);
	vec3 edge = halfsize - abs(p);
	float factor = .72*smoothstep(0.,.27,min(edge.x,edge.z))*(1.-smoothstep(.48,.74,roughness));
	return mix(fallback,vec4(min(image,vec3(3.)),1.),factor);
}
#endif
