shader_type particles;
render_mode disable_force, disable_velocity;

// Keep an axis-aligned box of world-space drops around the moving observer.
// Crossing a face only recycles the thin slab which just went out of view.
uniform vec3 span;
uniform vec2 wind;
uniform bool flakes;
uniform float intensity;
uniform sampler2D heights : filter_nearest, repeat_disable, hint_default_black;
uniform vec3 map_frame;
uniform sampler2D rooms : filter_nearest, repeat_disable, hint_default_black;
uniform bool campus;
uniform uint contact_side;
uniform bool grass_course;
uniform vec3 contact_state; // local seconds, wetness, pool supply

#include "res://game/main/rendering/shaders/includes/weather/rain_contact.gdshaderinc"

// The same noise used by the opaque surface shader, sampled only at touchdown.
float hash(vec3 p) {
	vec3 q = fract(p * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

#include "res://game/main/rendering/shaders/includes/weather/rain_basin.gdshaderinc"

vec2 landing(vec2 xz) {
	vec2 uv = (xz - map_frame.xy) / map_frame.z + .5;
	float roof = textureLod(heights, uv, 0.).r * 64.;
	if (campus) {
		// The daylight bake deliberately omits glass over the natatorium.
		vec4 plan = textureLod(rooms, (xz + vec2(192., 272.)) / 512., 0.);
		vec2 room = plan.b > .5 ? plan.ba : plan.rg;
		if (room.r > .5) { return vec2(max(roof, 24. * room.g / room.r), -1.); }
		// The bake sees the bed through transparent water. Match the actual
		// pond silt and fountain annulus. Bridge, rocks and coping stay above.
		if (!flakes && roof < .207) {
			vec2 pond = abs(xz - vec2(44.33, -25.633));
			if (abs(roof-.008) < .001 && pond.x < 15.3 && pond.y < 5.6) {
				return vec2(.142, 1.);
			}
			vec2 centre = xz - vec2(0., -87.);
			float r2 = dot(centre,centre);
			if (r2 > 1.87*1.87 && r2 < 4.29*4.29) { return vec2(.207, 1.); }
		}
	}
	return vec2(roof,0.);
}

vec3 random3(float id) {
	vec3 p = fract(vec3(id) * vec3(.1031, .11369, .13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.xxy + p.yzz) * p.zyx);
}

void start() {
	vec3 r = random3(float(INDEX) + 51.);
	CUSTOM = vec4(r.xy, r.z * 6.283185, 0.);
	TRANSFORM[3].xyz = EMISSION_TRANSFORM[3].xyz +
		(random3(float(INDEX) + 1391.) - vec3(.5, .38, .5)) * span;
}

// Reserve a small square from the existing particle budget. Only the entering
// row changes when the observer moves one cell. In flight, trace backwards
// from the chosen impact by the remaining fraction of a second.
void nearby_drop(uint id, vec3 eye, out vec3 point, inout vec4 custom, out vec4 tint) {
	vec2 slot = vec2(float(id%contact_side),float(id/contact_side));
	float width = float(contact_side);
	vec2 start_cell = floor(eye.xz*CONTACT_SCALE)-.5*width;
	vec2 cell = start_cell + mod(slot-start_cell,width);
	vec4 hit = rain_contact(cell,contact_state.x);
	vec2 xz = (cell + hit.xy) / CONTACT_SCALE;
	vec2 surface = landing(xz);
	point = vec3(xz.x,surface.x+.003,xz.y);
	float gain = contact_range(distance(point,eye)) * contact_weight(hit.w,intensity);
	float crown_scale = 1.;
	if (hit.z < 0.) {
		vec2 drift = wind*(1.07-.32*custom.x);
		point += vec3(drift.x,-mix(6.,10.2,custom.x),drift.y)*hit.z;
		if (point.y < landing(point.xz).x) { gain = 0.; }
		gain *= smoothstep(-.218,-.14,hit.z);
		custom.w = 0.;
	} else {
		custom.w = .001 + hit.z*(6.6+2.8*custom.x);
		if (surface.y < 0. || custom.w >= 1.) {
			gain = 0.;
		} else if (surface.y == 0. && gain > 0.) {
			// Water gets a crown. On damp stone only tiny beads scatter.
			vec2 p = xz * vec2(.73,-1.04);
			float depth = water_depth(contact_state.z,basin_relief(p),.0,.0,!campus);
			float pool = grass_course ? 0. : smoothstep(.015,.12,depth);
			crown_scale = .36 + .64*pool;
			gain *= mix(.34*contact_state.y,1.,pool);
		}
	}
	tint = vec4(crown_scale,1.,1.,gain);
}

void process() {
	vec3 eye = EMISSION_TRANSFORM[3].xyz;
	if (!flakes && INDEX < contact_side*contact_side) {
		vec3 point;
		nearby_drop(INDEX, eye, point, CUSTOM, COLOR);
		TRANSFORM[3].xyz = point;
	} else {
		vec3 minimum = eye - span * vec3(.5, .38, .5);
		vec3 p = TRANSFORM[3].xyz;
		float fall = mix(6., 10.2, CUSTOM.x);
		vec2 drift = wind * (1.07 - .32 * CUSTOM.x);
		if (flakes) {
			fall = mix(.68, 1.74, CUSTOM.x);
			CUSTOM.z += DELTA * (1.8 + 2.6 * CUSTOM.y);
			drift = wind * (.65 + .24 * CUSTOM.y)
				+ vec2(cos(CUSTOM.z), sin(CUSTOM.z * .75 + p.x * .42)) * .52;
			fall += .25 * sin(CUSTOM.z + p.z * .23);
		}
		// A rain impact briefly expands in place. Refill above the observer
		// after impact, keeping the emission density stable at ground level.
		if (CUSTOM.w > 0.) {
			CUSTOM.w += DELTA * (6.6 + 2.8 * CUSTOM.x);
			if (CUSTOM.w > 1.) {
				CUSTOM.w = 0.;
				p.y = minimum.y + span.y * (.82 + .18 * CUSTOM.y);
			}
		}
		float before = p.y;
		if (CUSTOM.w == 0.) { p += vec3(drift.x, -fall, drift.y) * DELTA; }
		p = minimum + mod(p - minimum, span);
		vec2 surface = landing(p.xz);
		float floor_y = surface.x;
		if (p.y <= floor_y && CUSTOM.w == 0.) {
			if (!flakes && surface.y >= 0. && before > floor_y && before - floor_y < .5 && fract(CUSTOM.z * 7.1) < .32) {
				CUSTOM.w = .001;
				p.y = floor_y + .006;
			} else {
				// If the camera is indoors this new position may still be below
				// a roof. Mask the drop until it is outdoors again.
				p.y = minimum.y + span.y * (.84 + .16 * CUSTOM.y);
			}
		}
		TRANSFORM[3].xyz = p;
		vec3 dist = abs((p - eye) / span);
		float fade = 1. - smoothstep(.35, .49, max(dist.x, dist.z));
		fade *= 1. - smoothstep(.27, .38, dist.y);
		float density = contact_weight(CUSTOM.y,intensity);
		if (CUSTOM.w > 0.) {
			fade *= 1. - contact_range(distance(p,eye));
			if (surface.y == 0.) { fade *= contact_state.y; }
		}
		COLOR = vec4(1., 1., 1., p.y > floor_y ? fade * density : 0.);
	}
}
