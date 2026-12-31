shader_type spatial;
render_mode cull_disabled;

// A lightweight cutout pass for the zelkova and clipped hedges.
uniform int detail_tier = 0;
#define CAMPUS_MOTION
#define CANOPY
#include "res://game/main/rendering/shaders/includes/surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/summer_surfaces.gdshaderinc"

void fragment() {
	bool leaf = UV2.x > 2.5;
	vec2 coord = vec2(.5 * (UV2.x-3.), UV2.y);
	float dist = -VERTEX.z;
	vec4 spray = vec4(1.,.68,.5,.5);
	float resolve = 0.;
	vec2 cluster = cluster_plane(local_point);
	if (leaf && leaf_distance < 124.) {
		spray = leaf_cluster(coord, cluster, leaf_distance, true, resolve);
	}
	ALPHA = spray.r;
	ALPHA_SCISSOR_THRESHOLD = .415;

	vec3 face = faceforward(NORMAL, -VIEW, NORMAL);
	vec3 wn = mat3(INV_VIEW_MATRIX) * face;
	vec4 base;
	vec4 profile = prop(273);
	float seed = hash(floor(MODEL_MATRIX[3].xyz*100.));
	if (leaf) {
		float height = smoothstep(2.,9.,local_point.z);
		float dry = .5+.24*sin(dot(world_point,vec3(.59,-.31,.41))+seed*6.)+.32*(seed-.5);
		vec3 tint = mix(vec3(.67,.81,.85),vec3(1.42,1.03,.56),dry);
		float group = sin(dot(local_point, vec3(2.4,1.96,2.51)));
		base.rgb = profile.yzw * tint * (.88+.18*height+.15*group);
		base.rgb *= mix(1., .065+1.54*spray.g, resolve);
		vec2 range_m = detail_tier == 0 ? vec2(44.,64.) :
				(detail_tier == 1 ? vec2(22.,34.) : vec2(10.,17.));
		float relief_weight = resolve * (1. - smoothstep(range_m.x, range_m.y, leaf_distance));
		if (relief_weight > 0.) {
			face = perturb(VERTEX, face, leaf_distance > 10. ? cluster : coord, spray.ba*2.-1., .69*relief_weight);
		}
		vec3 outward = normalize(vec3(local_point.x, local_point.z-5.35, -local_point.y));
		vec3 bent = mix(vec3(0,1,0), mat3(MODEL_MATRIX) * outward, .41);
		face = normalize(mix(face, mat3(VIEW_MATRIX)*bent, .24+.32*smoothstep(6.,23.,dist)));
		base.w = .62 - .065*group;
	} else {
		base = prop(0);
		vec3 ln = wn * mat3(MODEL_MATRIX);
		vec3 local_normal = normalize(vec3(ln.x,-ln.z,ln.y));
		face = sample_finish(base, profile, prop(272), vec3(0.), face, VERTEX, wn,
				local_normal, vec4(1.), seed, 0, 0.);
	}

	vec3 shade = cover_and_shadow(dist, wn);
	if (leaf && (weather_ground.x > 0. || weather_ground.z > 0.)) {
		float aim = max(wn.y, .12+.072*local_point.z);
		base.rgb = weather_leaf(base.rgb, aim, exposure_to_sky(shade.x), 1.);
	}
	vec4 ambient = sky_access(world_point,wn,shade.x);
	float shadow = 1. - .94 * shade.y;
	IRRADIANCE = vec4(irradiance_at(ambient,wn) / shadow, 1.);
	AO = shadow;
	AO_LIGHT_AFFECT = 1.;
	ALBEDO = base.rgb;
	NORMAL = face;
	ROUGHNESS = base.w;
	SPECULAR = leaf ? .24 : .18;
	BACKLIGHT = leaf ? base.rgb * .66 : vec3(0.);
}
