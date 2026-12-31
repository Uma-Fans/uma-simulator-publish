// A single set of values per world. Coordinates in the shared finish shaders
// are Blender's (X, -Z, Y). Heights and the room map below use Godot metres.
uniform vec4 weather_air = vec4(0.);    // rain, falling snow, cloud, soil moisture
uniform vec4 weather_ground = vec4(0.); // wetness, standing water, sun and shade snow
uniform int weather_tier = 0;
uniform float rain_seconds = 0.;

#include "res://game/main/rendering/shaders/includes/weather/rain_contact.gdshaderinc"

float exposure_to_sky(float overhead) {
	vec3 point = vec3(world_point.x, world_point.z, -world_point.y);
	if (use_site_maps) {
		// The roof bake excludes glass. The indoor map covers the pool hall and glasshouse.
		return (1.-smoothstep(.02,.78,overhead)) * (1.-room_at(point + vec3(0.,.08,0.),true));
	}
	if (map_frame.z <= 0.) { return 1.; }
	vec2 uv = (point.xz-map_frame.xy)/map_frame.z+.5;
	if (any(greaterThan(abs(uv-.5), vec2(.5)))) { return 1.; }
	float top = textureLod(roof_height,uv,0.).r * 64.;
	return 1.-smoothstep(.38,1.1,top-point.y);
}

// One drop per cell and cycle. Move the next impact as the old wave
// expires so the rain never repeats at a fixed set of points.
vec2 ripple_slope(vec2 p, float seconds) {
	vec2 i = floor(p);
	vec3 h = fract(i.xyx*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	h = fract((h.xxy+h.yzz)*h.zyx);
	float cycle = seconds*(1.15 + .62*h.y)+h.z;
	float age = fract(cycle);
	vec2 offset = fract(h.xy+floor(cycle)*vec2(.618,.414))-.5;
	vec2 r = fract(p)-.5-.24*offset;
	float d = length(r);
	// A leading crest and two diminishing circular waves. Keep the whole
	// packet inside the cell and damp the centre once the drop has landed.
	float wave = d - age*(.43-.095*age);
	float crest = sin(73.*wave) * smoothstep(-.222,-.023,wave) * (1.-smoothstep(.0,.045,wave));
	float splash = (1.-smoothstep(.0,.063,d))*(1.-smoothstep(.0,.18,age));
	float decay = smoothstep(.0,.07,age)*(1.-smoothstep(.23,1.,age));
	return r/max(d,.023) * ((.095*crest+.19*splash)*decay);
}

// The crown breaks in the first 0.12 s. A crest runs away from the impact,
// followed by a weaker trough and crest. Do this in the receiving shader so
// rings distort actual reflections and end at every wet/dry boundary.
vec2 contact_slope(vec2 p, float rain) {
	vec4 hit = rain_contact(floor(p), rain_seconds);
	if (hit.z <= 0.) { return vec2(0.); }
	vec2 delta = (fract(p) - hit.xy) / CONTACT_SCALE;
	float d = length(delta);
	float radius = hit.z * (.57 - .51*hit.z);
	float wave = d - radius;
	float crest = sin(166.*wave) * smoothstep(-.075,-.012,wave) * (1.-smoothstep(.0,.018,wave));
	float decay = smoothstep(.0,.026,hit.z)*(1.-smoothstep(.095,.39,hit.z));
	float strength = (.108+.058*hit.w) * contact_weight(hit.w,rain);
	return delta/max(d,.009) * (strength*decay*crest);
}

vec3 surface_rain(vec3 n, mat3 view, float pool, float dist, float seconds) {
	float near = 1.-smoothstep(3.,weather_tier == 0 ? 16. : 9.,dist);
	if (pool <= .001 || weather_air.x <= .001 || near <= 0.) { return n; }
	vec2 p = vec2(world_point.x,-world_point.y)*CONTACT_SCALE;
	float close = contact_range(dist);
	vec2 slope = vec2(0.);
	if (close > 0.) { slope = contact_slope(p,weather_air.x)*close; }
	if (close < 1.) {
		vec2 far_wave = ripple_slope(p, seconds);
		if (weather_tier == 0) {
			// A second, oblique set crosses the first without a shared lattice.
			mat2 turn = mat2(vec2(.8,.6),vec2(-.6,.8));
			far_wave += (ripple_slope(turn*p*1.23+2.7,seconds+.47)*turn)*.82;
		}
		slope += far_wave * ((1.-close)*weather_air.x);
	}
	return normalize(n + view * vec3(slope.x, 0., slope.y) * pool * near);
}

// A thin dusting collects on upward-facing leaves and on the upper edges
// of grass. At depth, snow hides most of the underlying leaf_tint.
vec3 weather_leaf(vec3 leaf_tint, float up, float exposed, float tip) {
	float coat = smoothstep(.0,.75,weather_ground.z) * smoothstep(.08,.88,up);
	coat *= exposed * tip;
	return mix(leaf_tint*(1.-.23*weather_ground.x*exposed),vec3(.74,.83,.94),coat);
}
