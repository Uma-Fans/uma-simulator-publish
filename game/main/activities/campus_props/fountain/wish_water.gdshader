shader_type spatial;
render_mode cull_disabled, depth_draw_never;

// The contact patch, thrown-up sheet, returning jet and airborne beads
// share a clock with the hand animation. All lengths are in metres.
uniform int part;
uniform float age;
uniform float weight;
varying float rim;
varying float life;

void vertex() {
	life = 1.;
	rim = 0.;
	if (part == 1 || part == 2) {
		vec2 radial = normalize(VERTEX.xz);
		float a = atan(radial.y, radial.x);
		float h = VERTEX.y + .5;
		if (part == 1) {
			// A thin, scalloped sheet thrown up by the leading edge.
			float tooth = .5 + .24*sin(9.*a + .62) + .17*sin(14.*a - age*16.) + .09*sin(21.*a);
			float tip = smoothstep(.29, .91, tooth) * smoothstep(.004, .064, age);
			float rise = max(0., age * (1.19 - 6.8 * age));
			float burst = smoothstep(.058, .152, age);
			float radius = .022 + .32 * age + (.011 + .023*tip)*h*h - .006*sin(PI*h);
			radius += .0045*sin(4.*a + h*6.) + burst*.011*sin(9.*a);
			radius += .0027*sin(8.*a + 13.*h - age*39.);
			VERTEX.xz = radial * radius;
			VERTEX.y = rise * h * (.48 + .86*tip + .13 * sin(3.*a)) - .009*(1.-h);
			VERTEX.y += .003*sin(27.*a + age*40.)*h*h;
			life = (1.-smoothstep(.118,.175,age)) * smoothstep(.0,.26,h);
			life *= 1. - burst*(1. - smoothstep(.12,.64,tooth));
		} else {
			// Inward collapse pushes a smaller, short-lived jet back up.
			float t = max(0., age - .062);
			float jet = .004 + .029 * pow(1.-h, 2.) + .0024*sin(3.*a + h*6.);
			VERTEX.xz = radial * max(.0016, jet + .004 * sin(h*12. - age*31.));
			VERTEX.z -= .013 * h*h;
			VERTEX.y = max(0., t * (1.26 - 5.7*t)) * h - .009*(1.-h);
			life = smoothstep(.064,.103,age) * (1.-smoothstep(.19,.273,age)) * smoothstep(.0,.31,h);
		}
		rim = smoothstep(.84, 1., h);
	} else if (part == 3) {
		vec4 seed = INSTANCE_CUSTOM;
		float t = max(0., age - .042*seed.y);
		float speed = 1.13 + .85 * seed.z;
		float y = t * (speed - 4.905*t);
		float angle = TAU * seed.x;
		vec2 outwards = vec2(cos(angle), sin(angle));
		float lateral = .41 + .82 * seed.w;
		vec3 velocity = vec3(lateral*outwards.x, speed - 9.81*t, lateral*outwards.y);
		// Stretch the leading beads along their individual trajectories.
		float size = (.0019 + .0039*seed.y) * smoothstep(0., .012, y);
		VERTEX += .27 * dot(VERTEX, velocity) * velocity;
		VERTEX *= size;
		VERTEX.xz += outwards * (.021 + lateral*t);
		VERTEX.y += max(0., y);
		life = smoothstep(0., .009, y);
	}
}

void fragment() {
	if (part == 0) {
		// A packet of crests with dark troughs. Small surface irregularities
		// break up the reflection as it spreads across the pool.
		vec2 q = UV - .5;
		float radius = length(q);
		float noise = sin(q.x*79. + age*13.) * cos(q.y*94. - age*8.);
		float depth = .026 + age*(.626 - .178*age) - radius + .0026*noise;
		float first = exp(-pow(abs(depth)/.005,2.)) + .36*exp(-pow(abs(depth+.017)/.004,2.));
		float second = exp(-pow(abs(depth-.047)/.007,2.));
		float third = exp(-pow(abs(depth-.084)/.006,2.));
		float crest = first + .66*second + .35*third;
		float trough = exp(-pow(abs(depth-.013)/.012,2.)) + .5*exp(-pow(abs(depth-.059)/.012,2.));
		float attenuation = (1.-smoothstep(.068, .85, age)) * smoothstep(.0,.024,radius);
		float glint = crest * (.59 + .39*noise);
		ALBEDO = vec3(.16,.42,.56) * glint;
		EMISSION = vec3(.45,.76,1.) * glint;
		ROUGHNESS = .15;
		ALPHA = weight * attenuation * (.47*glint + .58*trough);
	} else {
		vec3 n = part == 3 ? NORMAL : normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
		NORMAL = faceforward(n,-VIEW,n);
		float edge = pow(1. - clamp(dot(NORMAL,VIEW),.0,1.), 2.);
		float glint = pow(max(0.,dot(NORMAL, normalize(vec3(-.42,.73,.56)))),10.);
		float sky = smoothstep(-.06, .18, reflect(-VIEW,NORMAL).y);
		float shine = .013 + .61*edge + 1.81*glint + .62*rim + .23*sky;
		ALBEDO = vec3(.03, .17, .26);
		EMISSION = vec3(.49, .84, 1.) * shine;
		ROUGHNESS = .083;
		ALPHA = weight * life * clamp(.17 + .87*shine + (part == 3 ? .31 : .0), .0, .98);
	}
}
