// Foliage, ground cover and the detached racecourse are outdoors.
#ifndef GROUND_BLADES
#define LIT_INTERIORS
#endif
#include "res://game/main/rendering/shaders/includes/surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/windows.gdshaderinc"

#include "res://game/main/rendering/shaders/includes/summer_surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/weather/weather_finish.gdshaderinc"

uniform vec4 outdoor_haze = vec4(0.);
uniform ivec4 lamp_rows = ivec4(-1);

// Blender's masonry and floor nodes specify mortar, offset and pitch in metres.
vec4 bond(vec3 point, vec3 primary, float noise_value, int family, out float recess) {
	vec4 course = prop(7);
	vec4 second = prop(8);
	vec4 mortar = prop(9);
	vec4 layout = prop(10);
	vec2 p = (layout.x > 0.5 ? vec2(point.x + point.y, point.z) : point.xy) * layout.y;
	vec2 span = max(fwidth(p), vec2(0.00001));
	float line = floor(p.y / course.y);
	if (mod(line, max(layout.z, 1.0)) < 0.5) {
		p.x += course.w * course.x;
	}
	float pixel = max(span.x, span.y);
	if (family == 3 && pixel < 0.022) {
		p += 0.004 * (1.0 - smoothstep(0.006, 0.022, pixel)) * vec2(grain(vec3(p*73.0, 0.0)), grain(vec3(p*73.0, 7.0)));
	}
	vec2 cell = p / course.xy;
	float tint = clamp(hash(vec3(floor(cell), 1.0)) + second.w, 0.0, 1.0);
	vec3 brick = mix(primary, second.rgb, tint);
	vec2 border = (0.5 - abs(fract(cell) - 0.5)) * course.xy;
	// Keep the colour boundary crisp but roll the face into a recessed joint.
	// A wider shoulder on cut stone catches a grazing highlight at the edge.
	float bevel = (family == 3 ? 0.0024 : 0.0038) * layout.y;
	vec2 aa = max(span * 0.55, vec2(max(0.00001, course.z * mortar.w * 0.5)));
	vec2 joint = 1.0 - smoothstep(vec2(course.z) - aa, vec2(course.z) + aa, border);
	joint *= min(vec2(1.0), 2.0 * course.z / span);
	float grout = max(joint.x, joint.y);
	vec2 shoulder = 1.0 - smoothstep(vec2(course.z * 0.55) - aa, vec2(course.z + bevel) + aa, border);
	shoulder *= 1.0 - smoothstep(vec2(course.z), vec2(max(course.z * 4.0, 0.00001)), span);
	recess = max(shoulder.x, shoulder.y);
	vec3 color = mix(brick, mortar.rgb, grout) * mix(1.0, noise_value, layout.w);
	float fade = smoothstep(0.14, 0.7, max(span.x / course.x, span.y / course.y));
	// Preserve the area of the joints when courses shrink below a pixel.
	vec2 face = clamp(1.0 - 2.0 * course.z / course.xy, vec2(0.0), vec2(1.0));
	vec3 average = mix(mortar.rgb, (primary + second.rgb) * 0.5, face.x * face.y);
	return vec4(mix(color, average * (1.0 - 0.5 * layout.w), fade), grout * (1.0 - fade));
}

void fragment() {
	vec4 base = prop(0);
	vec4 optical = prop(1);
	vec4 glow = prop(2);
	vec4 coating = prop(3);
	vec4 finish = prop(4);
	vec4 stretch = prop(5);
	vec4 noise_params = prop(6);
	vec3 p = finish.z > 0.5 ? world_point : local_point;
	p = flowing_point(p, finish.w, TIME);
	vec4 finish_kind = prop(13);
	int family = int(finish_kind.x);
	float height = 0.0;
	float grout = 0.0;
	int mode = int(finish.x);
	vec4 info = prop(273);
	int kind = int(info.x);
	vec3 geometric = faceforward(NORMAL, -VIEW, NORMAL);
	vec3 facing = geometric;
	vec3 wn = mat3(INV_VIEW_MATRIX) * facing;
	vec3 ln = wn * mat3(MODEL_MATRIX);
	vec3 local_normal = normalize(vec3(ln.x,-ln.z,ln.y));
	vec4 land = landscape(world_point);
	float seed = hash(floor(MODEL_MATRIX[3].xyz * 100.0));
	if (kind == PAINT && (world_point.z < .021 || world_point.z > .046 || wn.y < .9)) {
		kind = 0;
	}
#ifdef GARDEN
	ALPHA = 1.;
	ALPHA_SCISSOR_THRESHOLD = .415;
	if ((row == pollen_rows.x || row == pollen_rows.y) && UV2.x >= 0.) {
		float grain_size = 1. - smoothstep(.9,4.,leaf_distance);
		float floret = grain(local_point*263.) * grain_size;
		base.rgb = mix(vec3(.16,.037,.006),vec3(.91,.46,.043),smoothstep(-.19,.22,floret));
		base.w = .74;
		facing = relief(VERTEX, facing, .0018*floret);
		glow.w = .22;
		kind = LEAF;
	} else if (UV2.x < -.5) {
		float cover_mask;
		float through;
		facing = garden_leaf(base, info, UV2, seed, facing, VERTEX, leaf_distance, cover_mask, through);
		ALPHA = cover_mask;
		optical.xy = vec2(0., .29);
		glow.w = through;
		kind = LEAF;
	} else
#endif
#ifdef GROUND_BLADES
	if (UV2.x > 6.5) {
		facing = pond_flower(base, info, UV2, seed, facing, VERTEX);
		optical.xy = vec2(0., .39);
		glow.w = UV2.x < 9.5 ? .18 : .67;
		kind = LEAF;
	} else
#endif
	if (kind == WINDOW) {
		// Closed town windows have no room mesh. Keep the interior dark
		// behind the reflection and filter the slats as they recede.
		float layer = floor((world_point.z+.15)/3.15);
		float suite = hash(vec3(floor((world_point.xy+.87)/9.4), layer)+seed);
		float gap = smoothstep(.39,.46,abs(fract(world_point.z/.054)-.5));
		float blind = (1.-smoothstep(.24,.65,suite)) * (1.-smoothstep(.014,.048,fwidth(world_point.z)));
		base.rgb = mix(info.yzw, vec3(.21,.18,.15)*(1.-gap*.67), blind*.71);
		base.w = .102 + suite*.072;
		optical.xy = vec2(.28,.57);
		// Occupied flats light up at slightly different times. Keep the
		// real see-through classroom panes in the separate glass pass.
		float lit = smoothstep(.18 + suite*.56, .38 + suite*.56, campus_light.a);
		glow.rgb += vec3(.65, .39, .20) * lit * (1. - gap * blind * .56) * step(.32, suite);
	} else if (kind == LEAF || kind == BLADE) {
		facing = foliage(base,info,land,seed,facing, mat3(VIEW_MATRIX));
		glow.w = kind == LEAF ? .64 : .27;
#ifdef GARDEN
		if (UV2.x > 2.5 && -VERTEX.z < 124.) {
			vec2 coord = vec2(.5*(UV2.x-3.),UV2.y);
			vec2 cluster = cluster_plane(local_point);
			float resolve;
			vec4 spray = leaf_cluster(coord, cluster, -VERTEX.z, UV2.x < 5.5, resolve);
			ALPHA = spray.r;
			base.rgb *= mix(.86,.22+1.29*spray.g,resolve);
			facing = perturb(VERTEX, facing, -VERTEX.z > 10. ? cluster : coord, spray.ba*2.-1., .75*resolve);
		}
#endif
	} else if (kind > 0) {
		if (mode == 2 && kind != MASONRY) {
			vec4 tile = bond(p, base.rgb, .72, family, height);
			base.rgb = tile.rgb;
			grout = tile.a;
		}
		facing = sample_finish(base, info, prop(272), finish_kind.yzw, facing, VERTEX, wn, local_normal, land, seed, mode, grout);
	} else if (mode == 1 || mode == 2) {
		vec3 coords = (mode == 2 && prop(10).x > 0.5) ? vec3(p.x + p.y, p.z, 0) : p;
		float value = pattern_noise(coords * stretch.xyz * noise_params.x,
				noise_params.y, noise_params.z, noise_params.w);
		if (mode == 2) {
			vec4 tiles = bond(p, base.rgb, value, family, height);
			base.rgb = tiles.rgb;
			grout = tiles.a;
		} else {
			height = value;
			if (stretch.w > 0.0) {
				height = pattern_noise(p * stretch.w, 2.0, 0.5, 0.0);
				value = mix(value, height, prop(10).x);
			}
			base.rgb = ramp(value);
		}
	} else if (mode == 4) {
		float stripe = dot(p, stretch.xyz) * prop(10).x;
		float fade = smoothstep(0.2, 1.0, fwidth(stripe));
		base.rgb = mix(ramp(fract(stripe)), base.rgb, fade);
		height = pattern_noise(p * noise_params.x, noise_params.y, noise_params.z, noise_params.w);
	}
	// Additional finish profile from the Blender material. Fade at the
	// pixel footprint so grain, cloth and brush marks never glitter at range.
	vec4 detail = prop(14);
	float extra_height = 0.0;
	if (kind == 0 && family > 0 && -VERTEX.z < 55.0) {
		float fade = 1.0 - smoothstep(38.0, 55.0, -VERTEX.z);
		vec3 at = local_point + hash(floor(MODEL_MATRIX[3].xyz * 100.0));
		float rate = 46.0;
		if (family == 2) {
			at *= vec3(1.0) - 0.982 * finish_kind.yzw;
			rate = 63.0;
		} else if (family == 3) { rate = 5.7; }
		else if (family == 4) { rate = 8.1; }
		else if (family == 10) { rate = 7.2; }
		float fine = pattern_noise(at * detail.x, 2.0, 0.57, 0.0);
		float broad = pattern_noise(at * rate, 2.0, 0.57, 0.0);
		if (family == 3 || family == 4) {
			// Dark kiln pits and lighter mineral flecks, independent of pointing.
			float pits = (1.0 - smoothstep(0.18, 0.355, fine)) * (1.0 - grout);
			float flecks = smoothstep(0.65, 0.82, fine) * (1.0 - grout);
			fine += 0.23 * flecks - 0.36 * pits;
			if (family == 4) {
				base.rgb *= 1.0 + fade * (0.11 * flecks - 0.13 * pits + 0.18 * (broad - 0.5));
			}
			base.w += fade * (0.10 * pits - 0.06 * flecks);
		} else if (family == 5) {
			float warp = dot(at, vec3(1.0, 0.036, 0.747)) * detail.x;
			float weft = dot(at, vec3(-0.03, 1.0, -0.861)) * detail.x;
			float aa = 1.0 - smoothstep(0.1, 0.7, max(fwidth(warp), fwidth(weft)));
			fine = mix(fine, 0.5 + 0.25 * sin(TAU * warp) * sin(TAU * weft), 0.51 * aa);
		}
		float variation = (mix(broad, fine, 0.44) - 0.5) * fade;
		base.rgb *= 1.0 + detail.y * variation;
		base.w = clamp(base.w - variation * detail.z + 0.15 * grout, 0.04, 1.0);
		extra_height = (fine - 0.5) * 0.46 * detail.w * fade * (1.0 - 0.6 * grout);
	}
	NORMAL = relief(VERTEX, facing, height * finish.y + extra_height);
	vec3 shade = cover_and_shadow(-VERTEX.z, wn);
	vec4 ambient = sky_access(world_point, wn, shade.x);
	weather_finish(base, optical, NORMAL, geometric, wn,
			shade, ambient.a, kind, 0., grout, mat3(VIEW_MATRIX), length(VERTEX), rain_seconds);
	// Project the brushing axis into the surface. Stretch the reflected
	// environment along the brush marks without requiring mesh tangents
	// or a second specular lobe on the whole shared campus material.
	vec3 reflection_normal = NORMAL;
	if (family == 2 && base.w > 0.06) {
		vec3 axis = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(finish_kind.y, finish_kind.w, -finish_kind.z);
		vec3 tangent = axis - NORMAL * dot(axis, NORMAL);
		float stretch_gloss = 0.39 * smoothstep(0.06, 0.38, base.w);
		reflection_normal = normalize(NORMAL + tangent * dot(VIEW, tangent) * stretch_gloss);
	}
	// AO attenuates both lighting terms. Keep bounce as the live sun
	// shadow hands over to the baked one behind the camera's near range.
	float shadow = 1.0 - .94 * shade.y;
	IRRADIANCE = vec4(irradiance_at(ambient,wn) / shadow,1.0);
	float contact = mix(.33+.67*land.r,1.,smoothstep(.05,.49,world_point.z));
	AO = (1.0-.22*grout) * contact * shadow;
	AO_LIGHT_AFFECT = mix(.25,1.,smoothstep(0.,.16,shade.y));
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, reflection_normal);
	// A rough surface reflects a wide cone of sky. The interpolated sky
	// visibility avoids hard square patches from the single overhead ray
	// through a gap in the canopy, especially when looking down.
	float cone_cover = mix(shade.x, 1.-smoothstep(.055,.92,ambient.a), smoothstep(.16,.51,base.w));
	vec4 surroundings = local_light(ray, base.w, cone_cover);
	if (kind == WINDOW) {
		surroundings = window_light(ray, wn, base.w, surroundings);
	}
#ifdef SCHOOL_BAYS
	if (optical.x > .19 || optical.z > .05) {
		surroundings = classroom_light(ray,base.w,surroundings);
	}
#endif
	RADIANCE = surroundings;
	ALBEDO = base.rgb;
	ROUGHNESS = base.w;
	METALLIC = optical.x;
	SPECULAR = optical.y;
	// Reduce sky highlights on the varnish under ceilings and tree cover.
	CLEARCOAT = finish.w > 0.0 ? 0.0 : optical.z * (1. - .88 * cone_cover);
	CLEARCOAT_ROUGHNESS = optical.w;
	if (row == lamp_rows.x || row == lamp_rows.y) {
		glow.rgb += vec3(2.85, 1.72, .84) * campus_light.a;
	} else if (row == lamp_rows.z || row == lamp_rows.w) {
		glow.rgb += vec3(4.6, 5.1, 5.7) * campus_light.a;
	}
	EMISSION = glow.rgb;
	BACKLIGHT = glow.w * base.rgb;
	RIM = coating.w;
	RIM_TINT = 0.8;
	// From indoors, restore the portion of storm fog that the environment
	// suppressed for nearby surfaces. Evaluate only beyond the room.
	if (use_site_maps && outdoor_haze.w > 0. && -VERTEX.z > 8.) {
		vec3 p = vec3(world_point.x,world_point.z,-world_point.y);
		float outside = 1.-room_at(p + .4*wn,true);
		float distance_m = length(VERTEX);
		float mist = (1.-exp(-outdoor_haze.w * distance_m))*smoothstep(8.,27.,distance_m);
		// Preserve the renderer's own fog on the shared race materials.
		ALBEDO *= 1.-outside*mist;
		EMISSION = mix(EMISSION,outdoor_haze.rgb,outside*mist);
	}
}
