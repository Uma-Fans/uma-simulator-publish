shader_type spatial;
// Premultiply only the scattered and transmitted components. The engine
// already weights specular reflection by Fresnel, even on a very clear pane.
render_mode cull_disabled, blend_premul_alpha;

#define CAMPUS_MOTION
#define LIT_INTERIORS
#include "res://game/main/rendering/shaders/includes/surfaces.gdshaderinc"

#include "res://game/main/rendering/shaders/includes/windows.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/weather/rain_window.gdshaderinc"

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

// Keep the source profile for geometry, flow and depth. The optical
// properties and surface relief all come from the swimming pool.
uniform int pool_row = -1;
uniform int detail_tier = 0;
const int BASIN = 1;
const int CURTAIN = 2;
const int SPRAY = 3;
const int POND = 4;
const int POOL = 5;
const vec3 ABSORPTION = vec3(0.45, 0.13, 0.085);
// Blue light returned by the pool mosaic, normalized to the blue channel.
const vec3 LINING = vec3(0.19, 0.69, 1.0);

// Focus the glass detail close to the eye. The trails follow gravity on
// vertical panes. Both sides of a classroom window see its exterior beads.
vec3 window_beads(vec3 face, vec3 n, mat3 view, float seconds, inout float glaze) {
	if (abs(n.y) > .45) { return face; }
	vec3 p = vec3(world_point.x,world_point.z,-world_point.y);
	vec3 exterior;
	float gain = pane_exposure(p,n,exterior);
	if (gain <= 0.) { return face; }
	vec3 side = normalize(cross(exterior,vec3(0.,1.,0.)));
	vec2 uv = vec2(dot(p,side),p.y);
	// Stagger adjacent narrow streams so that neighbouring drops slide
	// down the glass with different speeds and independent pauses.
	float seed = hash(vec3(floor(uv.x*29.),3.,5.));
	float t = seconds * (.42+.6*seed)+seed*45.;
	vec2 q = vec2(uv.x*29., uv.y*6. + t + .14*sin(6.*t));
	float r = hash(vec3(floor(q),12.7));
	vec2 d = fract(q)-vec2(.26+.48*r,.28);
	vec2 bead = vec2(d.x,d.y*3.6);
	float round_tip = 1.-smoothstep(.05,.22,length(bead));
	float trail = smoothstep(.0,.15,d.y)*(1.-smoothstep(.15,.68,d.y));
	trail *= 1.-smoothstep(.01,.064,abs(d.x));
	glaze = (round_tip+.32*trail)*gain*weather_air.x;
	vec3 slope = bead.x*side + vec3(0.,min(bead.y,.18),0.);
	return normalize(face + view*slope * (2.3*glaze*sign(dot(face,view*exterior))));
}

vec3 outdoor_lining() {
	return mix(LINING, vec3(.51, .81, .94), campus_light.a);
}

// A local reflection can pick up the moving player, pads, rails and lane
// dividers. The panorama remains visible when the ray leaves the frame,
// crosses a foreground silhouette, or travels past the nearby water.
vec4 reflected_water(vec3 point, vec3 direction, mat4 projection, mat4 inverse,
		mat4 to_world, vec4 background) {
	vec4 start = projection * vec4(point,1.);
	vec4 ray = projection * vec4(direction,0.);
	float previous = .018;
	// Keep the same short steps near the player on every tier. Fade back
	// to the panorama before the last sample (13.575 / 8.772 / 3.992 m).
	int steps = detail_tier == 0 ? 15 : (detail_tier == 1 ? 12 : 8);
	int refinements = detail_tier == 0 ? 4 : (detail_tier == 1 ? 3 : 2);
	vec2 reach = detail_tier == 0 ? vec2(9.,13.5) : (detail_tier == 1 ? vec2(6.,8.75) : vec2(2.5,3.95));
	for (int i = 1; i <= steps; i++) {
		float t = float(i) * (.035 + float(i)*.058);
		vec4 test = start + t*ray;
		vec2 uv = .5 + .5 * test.xy / max(.001, test.w);
		vec2 rim = min(uv, 1.-uv);
		if (min(rim.x,rim.y) <= 0. || test.w < .01) { break; }
		float depth = textureLod(scene_depth,uv,0.).r;
		// Forward+ uses reversed depth. A larger value is nearer.
		if (depth * test.w > test.z) {
			// Refine the depth crossing. Recheck the reconstructed point
			// because the ray can pass behind the edge of a foreground object.
			for (int j = 0; j < refinements; j++) {
				float mid = .5*(t+previous);
				vec4 clip = start + mid * ray;
				vec2 coord = .5 + .5*clip.xy/clip.w;
				float z = textureLod(scene_depth,coord,0.).r;
				if (z * clip.w > clip.z) {
					t = mid;
					uv = coord;
					depth = z;
				} else {
					previous = mid;
				}
			}
			vec4 sample_point = inverse * vec4(uv*2.-1., depth, 1.);
			vec3 local = sample_point.xyz / max(sample_point.w, .0001);
			float mismatch = abs(local.z - point.z - direction.z*t);
			float above = (to_world * vec4(local,1.)).y - world_point.z;
			float weight = smoothstep(.0,.035,min(rim.x,rim.y)) * smoothstep(.001,.022,above);
			weight *= (1.-smoothstep(.03, .14+.018*t, mismatch)) * (1.-smoothstep(reach.x,reach.y,t));
			vec3 light = textureLod(scene_color,uv,0.).rgb;
			return mix(background,vec4(light,1.),weight);
		}
		previous = t;
	}
	return background;
}

void fragment() {
	int water = int(prop(4).w);
	bool surface = water == POOL || water == POND || water == BASIN;
	int material = water != 0 && pool_row >= 0 ? pool_row : row;
	vec4 base = texelFetch(finishes, ivec2(0, material), 0);
	vec4 optics = texelFetch(finishes, ivec2(3, material), 0);
	float shimmer = 0.0;
	float glaze = 0.;
	vec3 facing = faceforward(NORMAL, -VIEW, NORMAL);
	if (water != 0) {
		// Two crossing wave trains on every horizontal surface. Stretch
		// their coordinates along the flow on falling sheets and drops.
		vec3 a;
		vec3 b;
		if (surface) {
			a = (local_point + TIME * vec3(0.142,-0.054,0.018)) * vec3(0.74,1.9,1.0) * 3.7;
			b = (local_point + TIME * vec3(-0.07,0.125,0.019)) * vec3(1.6,0.85,1.0) * 8.9;
		} else {
			a = (local_point + TIME * vec3(0.053,0.027,2.35)) * vec3(2.65,2.65,0.29) * 13.0;
			b = (local_point + TIME * vec3(-0.04,0.017,3.91)) * vec3(3.45,3.45,0.35) * 24.0;
		}
		// Warp the finer train with the first one. Reusing that sample
		// avoids two independent three-component distortion fields.
		float primary = pattern_noise(a, 2.0, 0.57, 0.0);
		float cross_wave = pattern_noise(b + 0.36 * primary, 1.5, 0.57, 0.0);
		float waves = mix(primary, cross_wave, 0.34);
		float height = waves * texelFetch(finishes, ivec2(15, material), 0).x;
		if (surface) {
			float phase = dot(local_point.xy, vec2(15.0, -6.0)) - 3.9 * TIME + waves * 2.0;
			float crest = sin(phase) * (1.0 - smoothstep(0.8, 3.0, fwidth(phase)));
			height += crest * 0.0014;
			// A shallow bed catches narrow moving bands of focused sunlight.
			shimmer = 0.16 * smoothstep(0.65, 1.0, crest + 2.0 * (cross_wave - 0.5));
		} else {
			// The falling pattern is much finer, so limit its slope.
			height *= water == SPRAY ? 0.13 : 0.35;
		}
		facing = relief(VERTEX, facing, height);
		base.w = 0.009 + 0.094 * cross_wave;
	} else {
		// Slight broad waviness in manufactured glass. Preserve the view
		// through both faces, including bus and classroom interiors.
		float waviness = 0.5 + 0.55 * grain(local_point * 2.6);
		facing = relief(VERTEX, facing, 0.0015 * waviness);
		base.w = mix(0.034, 0.10, waviness);
		if (weather_air.x > .001 && -VERTEX.z < 7.) {
			float reach = detail_tier == 2 ? 3.5 : 7.;
			float distance_m = length(VERTEX);
			if (distance_m < reach) {
				float fade = 1.-smoothstep(reach*.48,reach,distance_m);
				vec3 beads = window_beads(facing,mat3(INV_VIEW_MATRIX)*NORMAL,mat3(VIEW_MATRIX),rain_seconds,glaze);
				facing = normalize(mix(facing,beads,fade));
				glaze *= fade;
			}
		}
	}
	NORMAL = facing;
	vec3 shade = cover_and_shadow(-VERTEX.z, mat3(INV_VIEW_MATRIX) * NORMAL);
	if (surface && water != POOL && weather_air.x > 0.) {
		NORMAL = surface_rain(facing, mat3(VIEW_MATRIX), exposure_to_sky(shade.x), length(VERTEX), rain_seconds);
	}
	IRRADIANCE = vec4(irradiance_at(sky_access(world_point, mat3(INV_VIEW_MATRIX) * NORMAL, shade.x), mat3(INV_VIEW_MATRIX) * NORMAL), 1.0);
	AO = (1.0 - 0.45 * shade.x) * (1.0 - 0.62 * shade.y);
	AO_LIGHT_AFFECT = shade.y;
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	vec4 environment = local_light(reflected, base.w, shade.x);
	vec2 range_m = detail_tier == 0 ? vec2(18.,28.) : (detail_tier == 1 ? vec2(13.,21.) : vec2(8.,14.));
	if (water == 0) {
		environment = window_light(reflected, mat3(INV_VIEW_MATRIX) * NORMAL, base.w, environment);
	} else if (surface && FRONT_FACING && reflected.y > .01 && -VERTEX.z < range_m.y) {
		vec4 nearby = reflected_water(VERTEX, reflect(-VIEW,NORMAL), PROJECTION_MATRIX,
				INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, environment);
		environment = mix(nearby,environment,smoothstep(range_m.x,range_m.y,-VERTEX.z));
	}
	RADIANCE = environment;
	ROUGHNESS = base.w;
	// IOR 1.333 gives about 2% normal-incidence reflection, 1.5 gives 4%.
	float ratio = (optics.z - 1.0) / (optics.z + 1.0);
	float f0 = ratio * ratio;
	SPECULAR = 2.5 * ratio;
	float fresnel = mix(f0, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0));
	float coverage = optics.x * (1.0 - optics.y);
	if (water == 0) {
		// The source alpha includes a sky tint. Keep a thin tint, letting
		// the actual environment supply the reflected colour.
		coverage *= .26;
		base.rgb = mix(base.rgb, vec3(.14,.18,.178), .39);
		// Fine dust increases scattering on the lower part of the pane.
		float dust = .5 + grain(world_point*vec3(19.,19.,3.2));
		coverage += dust*.009 + glaze*.09;
	} else if (water == CURTAIN || water == SPRAY) {
		// Entrained air brightens the thin foam on the same clear liquid.
		float air = water == SPRAY ? 0.42 : 0.08;
		coverage = mix(coverage, 1.0, air);
		base.rgb = mix(base.rgb, vec3(1.0), air);
	}
	float scatter = coverage * (1.0 - fresnel);
	ALBEDO = base.rgb * scatter;
	EMISSION = texelFetch(finishes, ivec2(2, material), 0).rgb * scatter;
	ALPHA = fresnel + scatter;

	if (water == CURTAIN && FRONT_FACING) {
		// Refract across the thin falling sheet and the three jets.
		vec3 bent = refract(-VIEW, NORMAL, 1.0 / optics.z);
		vec4 hit = PROJECTION_MATRIX * vec4(VERTEX + 0.028 * bent, 1.0);
		vec2 uv = 0.5 + 0.5 * hit.xy / max(0.001, hit.w);
		float z = textureLod(scene_depth, uv, 0.0).r;
		vec2 rim = min(uv, 1.0 - uv);
		float valid = smoothstep(0.0, 0.02, min(rim.x, rim.y)) * step(z * hit.w, hit.z);
		vec3 behind = textureLod(scene_color, uv, 0.0).rgb;
		// The spillway runs over the vertical part of the same lining.
		if (world_point.z < 0.53) {
			float light = dot(behind, vec3(0.2126, 0.7152, 0.0722));
			behind = mix(behind, light * outdoor_lining(), 0.75);
		}
		EMISSION += behind * (1.0 - ALPHA) * valid;
		ALPHA = mix(ALPHA, 1.0, valid);
	} else if (surface && FRONT_FACING) {
		vec3 bent = refract(-VIEW, NORMAL, 1.0 / optics.z);
		vec3 ray = mat3(INV_VIEW_MATRIX) * bent;
		// Distances from the water surface to the authored lining, in metres.
		float depth = water == POOL ? 1.355 : world_point.z - (water == POND ? 0.008 : 0.054);
		if (water == BASIN && world_point.z > 0.4) {
			depth = world_point.z - 0.504;
		}
		float travel = max(depth, 0.0) / max(0.01, -ray.y);
		if (water == POOL) {
			vec2 wall = vec2(7.467, 12.48) - sign(ray.xz) * (world_point.xy - vec2(144.0, 57.0)) * vec2(1.0, -1.0);
			vec2 side = wall / max(abs(ray.xz), vec2(0.0001));
			travel = max(0.0, min(travel, min(side.x, side.y)));
		}
		vec4 hit = PROJECTION_MATRIX * vec4(VERTEX + travel * bent, 1.0);
		vec2 uv = (hit.xy / max(0.001, hit.w)) * 0.5 + 0.5;
		// Ease back to the unbent ray near the edge of the screen. This
		// keeps the shallow lining visible without sampling offscreen.
		vec2 fade = smoothstep(vec2(0.0), vec2(0.04), min(uv, 1.0 - uv));
		float edge = fade.x * fade.y;
		if (water != POOL) {
			uv = mix(SCREEN_UV, uv, edge);
			edge = 1.0;
		}
		// Fall back to ordinary blending when a swimmer, rope, lily or
		// coping stone occludes the projected hit.
		float z = textureLod(scene_depth, uv, 0.0).r;
		vec4 opaque = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, z, 1.0);
		vec3 sample_pos = (INV_VIEW_MATRIX * (opaque / max(opaque.w, 0.0001))).xyz;
		float below = world_point.z - sample_pos.y;
		float valid = edge * smoothstep(0.005, min(0.30, max(0.016, depth * 0.65)), below);
		valid *= step(0.000001, z) * step(0.001, hit.w);
		vec3 through = exp(-travel * ABSORPTION);
		vec3 bed = textureLod(scene_color, uv, 0.0).rgb;
		if (water != POOL) {
			// The thin outdoor layers expose dark green silt and bright
			// celadon. Keep the bed's relief and cast shadows, but balance
			// its reflected light toward the blue of the pool lining.
			float bottom = 1.0 - smoothstep(0.012, 0.045, abs(below - depth));
			float light = dot(bed, vec3(0.2126, 0.7152, 0.0722));
			float gain = water == POND ? 1.16 : 0.40;
			light *= 1.0 + shimmer * (1.0 - shade.y) * (1. - .92 * campus_light.a);
			bed = mix(bed, light * gain * outdoor_lining(), bottom);
		} else if (campus_light.a > 0.) {
			// The lit hall raises the ambient on the mosaic too. Account
			// for the path from the ceiling lights down into the pool,
			// in addition to the usual return path towards the viewer.
			float submerged = clamp(below, 0., depth);
			bed *= exp(-submerged * campus_light.a * vec3(.95, .74, .64));
		}
		float transmitted = (1.0 - fresnel) * valid;
		EMISSION += bed * through * transmitted;
		vec3 haze = base.rgb * (1.0 - through) * 0.28;
		ALBEDO = mix(ALBEDO, haze * (1.0 - fresnel), valid);
		ALPHA = mix(ALPHA, 1.0, valid);
	}
}
