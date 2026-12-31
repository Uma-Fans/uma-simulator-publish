shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;

uniform float clock;
uniform bool local_wear = false;
varying flat float age;
varying flat float piece;
varying flat float seed;
varying flat float turf;
varying flat float weight;
varying flat float side;
varying flat float wet;
varying flat float snow;
varying flat float water;
varying flat float pavement;
varying flat float lifetime;

void vertex() {
	age = max(0.,clock-INSTANCE_CUSTOM.x);
	piece = UV2.x;
	seed = fract(INSTANCE_CUSTOM.y + piece*0.7234);
	float ground = mod(INSTANCE_CUSTOM.z,4.);
	turf = float(ground == 1.);
	pavement = float(ground >= 2.);
	wet = mod(floor(INSTANCE_CUSTOM.z/4.),16.)/15.;
	snow = floor(INSTANCE_CUSTOM.z/64.)/15.;
	// Firm paths displace a sheet of water. Most drops from soil carry
	// sediment, and a settled layer of powder suppresses the spray.
	water = wet * (1.-smoothstep(.08,.45,snow)) * (ground == 0. ? .36 : (ground == 1. ? .58 : 1.));
	// The longer-lived, lit depression responds to new snow and thaw in
	// ground_wear. Keep only the freshly pressed tread here on soft ground.
	bool settles = local_wear && (snow > .0 || (ground == 0. && wet > .08));
	lifetime = settles ? 1.25 : (snow > .0 ? 10. : (wet > .0 ? 4. : 2.4));
	side = INSTANCE_CUSTOM.w < 0. ? 1. : -1.;
	weight = abs(INSTANCE_CUSTOM.w);
	// Even the fastest grain (2.84 m/s upwards) lands within 0.58 s.
	if (age >= lifetime || (piece > 0. && (ground == 3. || age > .60))) {
		VERTEX = vec3(0.);
	} else if (piece == 1. && water > .62) {
		// A spreading ellipse lies in the plane of the contact.
		VERTEX *= age < .35 ? 1. + age*(3. + 4.*weight) : 0.;
	} else if (piece > 0.) {
		// Each grain follows its own short trajectory against gravity.
		vec3 h = fract(seed * vec3(23.17,16.24,51.59));
		vec3 v = vec3(2.1*(h.x-.5),1.1+1.59*h.y,-.56-1.74*h.z) * weight;
		float size = .006+.018*h.y;
		float stretch = 1.-turf*.69;
		if (wet+snow > 0.) {
			float kick = (.28+.72*weight)*smoothstep(.0,.47,max(wet,snow));
			v = vec3(3.1*(h.x-.5),1.2+1.64*h.y,-.45-2.75*h.z)*kick;
			v *= mix(.57,1.,max(max(water,snow), ground == 0. ? wet*.68 : .0));
			size *= mix(.66,1.82,snow);
			stretch = mix(.95,.52,water);
		}
		vec3 p = age*v - vec3(0.,4.905*age*age,0.);
		float theta = seed*6.283 + age*(17.+9.*h.z);
		vec3 axis = vec3(cos(theta),sin(theta),0.);
		vec3 other = vec3(sin(theta)*.5,-cos(theta)*.5,.866);
		VERTEX = p.y > 0. ? p + (axis*UV.x + other*UV.y*stretch)*size : vec3(0.);
	}
}

void fragment() {
	if (piece == 0.) {
		vec2 toe = (UV-vec2(0.,.32))*vec2(1.42,1.82);
		vec2 heel = (UV+vec2(0.,.58))*vec2(1.94,3.);
		float sole = min(length(toe),length(heel));
		float tread = smoothstep(.08,.47,abs(fract(UV.y*5.+abs(UV.x)*.75)-.5));
		float print_mask = (1.-smoothstep(.68,1.12,sole)) * (.65 + .35*tread);
		ALBEDO = mix(vec3(.17,.061,.018),vec3(.051,.106,.018),turf);
		ALPHA = print_mask*mix(.43,.18,turf)*(1.-smoothstep(.4,2.4,age))*weight;
		if (wet+snow > 0.) {
			// A longer toe box, a narrow heel and an inset along the
			// inner arch leave opposite impressions for the two feet.
			float front = smoothstep(-.46,.35,UV.y);
			float arch = 1.-smoothstep(.0,.42,abs(UV.y+.18));
			float span = .46+.17*front-.13*arch;
			float x = (side*UV.x-.105*arch+.058*front)/span;
			sole = length(vec2(x,max(0.,abs(UV.y)-.47)/.36));
			float lugs = smoothstep(.09,.22,abs(fract(UV.y*5.8-.42*abs(x))-.5));
			print_mask = (1.-smoothstep(.82,1.04,sole))*(.67+.33*lugs);
			float powder = smoothstep(.02,.5,snow);
			float rim = smoothstep(.89,1.03,sole)*(1.-smoothstep(1.03,1.2,sole));
			vec3 imprint = mix(vec3(.056,.024,.011),vec3(.032,.066,.082),water);
			ALBEDO = mix(imprint,mix(vec3(.19,.26,.34),vec3(.76,.85,.94),rim),powder);
			float density = mix(wet*(.68-.37*water),.72,powder);
			ALPHA = max(print_mask,rim*powder)*density*(.74+.26*weight)*(1.-smoothstep(.4,lifetime,age));
		}
	} else if (piece == 1. && water > .62) {
		// Displaced water forms broken arcs on either side of the shoe.
		float radius = length(UV) + .028*sin(UV.y*13. + seed*6.);
		float wave = 1.-smoothstep(.01,.105,abs(radius-.77));
		float inner = 1.-smoothstep(.0,.12,abs(radius-.57));
		float arc = smoothstep(.09,.61,abs(UV.x))*(.71+.29*sin(UV.y*9.+seed*14.));
		ALBEDO = vec3(.51,.63,.70);
		ALPHA = (wave+.4*inner)*arc*water*.36*(1.-smoothstep(.0,.35,age));
	} else {
		ALBEDO = mix(vec3(.32,.168,.068),vec3(.15,.32,.048),turf)*(.5+seed);
		ALPHA = (1.-smoothstep(.42,1.,dot(UV,UV)))*.95;
		if (wet+snow > 0.) {
			float drop = max(pavement, smoothstep(seed-.09,seed+.09,water));
			vec3 spray = mix(vec3(.079,.033,.011),vec3(.59,.78,.94),drop);
			ALBEDO = mix(spray,vec3(.79,.87,.96),smoothstep(.04,.38,snow))*(.8+.5*seed);
			ALPHA *= mix(.95,.60,drop)*smoothstep(.0,.21,max(snow,wet));
		}
	}
}
