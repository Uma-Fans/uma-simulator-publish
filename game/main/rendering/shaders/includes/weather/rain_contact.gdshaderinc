// Nearby rain is indexed by landing site. Both GPU stages reconstruct exactly
// the same event, even while the eye crosses a cell boundary. A negative age
// means this drop is still in flight. No contact buffer or readback is needed.
const float CONTACT_SCALE = 2.12;

vec4 rain_contact(vec2 cell, float seconds) {
	vec3 h = fract(cell.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	h = fract((h.xxy + h.yzz) * h.zyx);
	float rate = 1.18 + .46*h.y;
	float cycle = seconds*rate + h.z + .36;
	float age = (fract(cycle)-.36)/rate;
	vec2 jitter = fract(h.xy + floor(cycle)*vec2(.618,.414));
	return vec4(.5 + .28*(jitter-.5), age, fract(jitter.x*7.3 + jitter.y*16.));
}

float contact_weight(float seed, float rain) {
	return smoothstep(seed*.78, seed*.78 + .22, rain);
}

float contact_range(float distance_m) {
	return 1. - smoothstep(3.5, 4.7, distance_m);
}
