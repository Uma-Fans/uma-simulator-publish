// A horizontal catchment needs just four corners, half the samples of the
// volume noise used for the underlying scans. Strips share world coordinates.
float catchment(vec2 p) {
	vec3 cell = vec3(floor(p),0.);
	vec2 u = smoothstep(0.,1.,fract(p));
	float a = mix(hash(cell), hash(cell+vec3(1.,0.,0.)), u.x);
	float b = mix(hash(cell+vec3(0.,1.,0.)), hash(cell+vec3(1.,1.,0.)), u.x);
	return mix(a,b,u.y)-.5;
}

float basin_relief(vec2 p) {
	return .69*catchment(p) + .31*catchment(p*4.38+5.21);
}

float water_depth(float supply, float glen, float grain_mask, float joint, bool dirt) {
	float basin = .61 + glen + .16*grain_mask + .14*joint;
	return sqrt(supply) * (dirt ? .49 : .565) - basin;
}
