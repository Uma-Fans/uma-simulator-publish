#include "res://game/main/rendering/shaders/includes/weather/rain_basin.gdshaderinc"

// Apply after the dry scan so grain, grooves and pavement joints first absorb
// moisture, then disappear under water or a thick layer of snow.
void weather_finish(inout vec4 base, inout vec4 optical, inout vec3 face,
		vec3 geometric, vec3 wn, vec3 shade, float sky_view, int kind, float lane, float grout,
		mat3 view, float dist, float seconds) {
	if (weather_ground == vec4(0.) && weather_air.w == 0.) { return; }
	float exposed = exposure_to_sky(shade.x);
	if (exposed <= .001) { return; }
	// The top-down map gives a sharp edge where it meets a tree crown.
	// On paths below the trees, let surrounding foliage catch a fraction
	// of the precipitation even when the vertical ray happens to be clear.
	if (use_site_maps && world_point.z < .4 && wn.y > .7) {
		exposed *= .66+.34*smoothstep(.10,.61,sky_view);
	}
	if (kind == BLADE || kind == LEAF) {
		base.rgb = weather_leaf(base.rgb,wn.y,exposed,1.);
		return;
	}
	float up = clamp(wn.y,0.,1.);
	float wet = exposed * (kind == EARTH ? weather_air.w : weather_ground.x);
	wet *= mix(.28,1.,up);
	float porous = kind == LAWN || kind == EARTH || kind == BARK ? 1. : 0.;
	base.rgb *= 1.-wet*mix(.42,.54,porous)*(1.-optical.x);
	base.w = mix(base.w, max(.08,base.w*mix(.29,.65,porous)),wet);
	optical.y = mix(optical.y,.37,wet*(1.-optical.x));
	if (up < .18) { return; }
	bool pavement = kind == ROAD || kind == PAVING || kind == STONE || kind == PAINT;
	bool ponding = (pavement || kind == EARTH) && up > .96 && weather_ground.y > .01;
	if (!ponding && weather_ground.w <= .0 && weather_ground.z <= .0) { return; }
	// One stable topography for all finishes, including shared track strips.
	// Small-scale relief fades with distance. The broadest patches persist.
	vec2 p = world_point.xy * vec2(.73,1.04);
	float glen = basin_relief(p);
	float near = 1.-smoothstep(7.,weather_tier == 2 ? 15. : 34.,dist);
	float grain_mask = near > 0. ? catchment(p*21.7)*near : 0.;
	if (ponding) {
		// Paving drains at the joints. Keep the original bevel and mineral
		// relief visible through the shallow film around each depression.
		float joint = kind == PAVING ? max(grout,smoothstep(.025,.19,1.-dot(face,geometric))) : 0.;
		float supply = weather_ground.y * exposed;
		float depth = water_depth(supply, glen, grain_mask, joint, kind == EARTH);
		float hold = smoothstep(.96,.996,up)*smoothstep(.02,.21,supply);
		float damp = hold*smoothstep(-.122,.016,depth);
		float pool = hold*smoothstep(-.043,.084,depth)*(1.-.78*joint);
		float deep = smoothstep(.023,.21,depth);
		// The darker rim dries last. Smooth only the deepest water, with
		// a rougher, sediment-filled surface on the dirt track.
		base.rgb *= 1.-.23*damp+.07*pool;
		base.w *= 1.-.2*damp;
		float film = mix(.185,.088,deep) + .043*grain_mask + (kind == EARTH ? .034 : 0.);
		base.w = mix(base.w,film,pool);
		optical.xyz = mix(optical.xyz,vec3(0.,.335,0.),pool);
		face = normalize(mix(face,geometric,pool*mix(.49,.94,deep)));
		face = surface_rain(face,view,pool,dist,seconds);
	}
	// Retain snow in shade and along a track's verges. A sloped roof
	// catches less than a level one. Vertical faces cannot turn white.
	// The baked sky view is stationary. The directional shadow blend is
	// camera dependent and would move a thaw line with the observer.
	float shadow = 1.-smoothstep(.27,.94,sky_view);
	float snow = mix(weather_ground.z,weather_ground.w,shadow);
	snow *= exposed*smoothstep(.18,.89,up)*(1.-.37*lane);
	if (kind == EARTH) { snow *= .73; }
	if (snow <= .001) { return; }
	float field = snow - .57*glen + .16*grain_mask;
	float coat = smoothstep(.04,.67,field)*smoothstep(.0,.1,snow);
	coat *= 1.-.22*lane;
	vec3 powder = vec3(.83,.89,.95) * (1.+.18*grain_mask-.21*glen);
	base.rgb = mix(base.rgb,powder,coat);
	base.w = mix(base.w,.84,coat);
	optical.xyz = mix(optical.xyz,vec3(0.,.25,0.),coat);
	face = normalize(mix(face,geometric,.64*coat));
}
