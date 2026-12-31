// Each triangle carries its original material index in UV.x. The floating-point
// table holds the Principled settings plus the Blender color ramp in texels 16–271. Columns 272–273 hold the physical scan profile.
uniform sampler2D finishes : filter_linear, repeat_disable;
varying flat int row;
varying vec3 local_point;
varying vec3 world_point;
#if defined(CANOPY) || defined(GARDEN)
varying float leaf_distance;
#endif

#include "res://game/main/rendering/shaders/includes/daylight.gdshaderinc"

// UV.y is zero on stationary geometry. The four water meshes use the
// Blender shape-key offsets at 24 fps, shared between the two shaders.
uniform int water_frames = 36;
uniform sampler2D water_offsets : filter_nearest, repeat_disable;
uniform sampler2D site_grounds : filter_linear_mipmap, repeat_disable;
uniform sampler2D site_verges : filter_linear_mipmap, repeat_disable;
#ifdef CAMPUS_MOTION
const float FOLIAGE_SWAY = 0.30;
#endif
#ifdef GARDEN
uniform ivec2 pollen_rows;
#endif

vec3 flow_offset(int id, int frame_id, int rows) {
	return texelFetch(water_offsets, ivec2(id % 2048, frame_id * rows + id / 2048), 0).xyz;
}

void vertex() {
#if defined(CAMPUS_MOTION) && !defined(CANOPY)
	if (UV.y > 0.5) {
		int id = int(round(UV.y)) - 1;
		float cursor = mod(TIME * 24.0, 36.0) * (float(water_frames) / 36.0);
		int phase = int(cursor);
		int rows = textureSize(water_offsets, 0).y / water_frames;
		VERTEX += mix(flow_offset(id, phase, rows), flow_offset(id, (phase + 1) % water_frames, rows), fract(cursor));
	}
#endif
	row = int(round(UV.x));
	// Object texture coordinates in the source file are Z up, in metres.
	local_point = vec3(VERTEX.x, -VERTEX.z, VERTEX.y);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_point = vec3(p.x, -p.z, p.y);
#if defined(CANOPY) || defined(GARDEN)
	// Keep alpha testing in the shadow pass in step with the visible crown.
	leaf_distance = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, p);
#endif
#ifdef CAMPUS_MOTION
	// Coordinates stay fixed at the rest pose so bark and leaves travel
	// with the branches. The original tree wells and grass roots stay put.
#ifdef GARDEN
	if ((row == pollen_rows.x || row == pollen_rows.y) && UV2.x >= 0.) {
		// The centres of the climbing roses stand well above the nested
		// petals. Set them into the cup and flatten the dome slightly.
		if (row == pollen_rows.y && local_point.z > .55) {
			VERTEX.y -= .017 + .008*NORMAL.y;
			VERTEX.xz -= .003 * NORMAL.xz;
		} else if (row == pollen_rows.x) {
			VERTEX.y -= .005*NORMAL.y;
		}
	} else if (UV2.x < -.5) {
		// Keep every stem attached. Individual palm fronds bend farther
		// from the rib than a flower petal in the same passing breeze.
		if (leaf_distance < 36.) {
			float phase = dot(p.xz,vec2(.34,.21));
			float wave = sin(TIME*1.84+phase) + .43*sin(TIME*4.23+phase+p.y*4.5);
			float swing = UV2.x < -12.5 ? .016 : .0042;
			float amount = FOLIAGE_SWAY * swing * UV2.y * wave * (1.-smoothstep(16.,36.,leaf_distance));
			VERTEX += transpose(mat3(MODEL_MATRIX)) * foliage_wind(.42) * amount;
		}
	} else
#endif
	if (UV2.x > 6.5) {
		// The pad groups start 2 mm above the water. Settle the rims
		// into the ripples and open the larger outside petals.
		float ripple = .0014 * sin(TIME*2.4 + dot(p.xz, vec2(2.8,4.3)));
		if (UV2.x < 9.5) {
			vec2 disk = UV2 - vec2(8.,0.);
			float edge = dot(disk,disk);
			float fold = sin(dot(p.xz,vec2(19.5,27.3)));
			VERTEX.y = VERTEX.y * .15 + ripple + edge * .0022*fold;
			VERTEX.xz += disk*edge*.009*fold;
		} else {
			vec2 petal = UV2 - vec2(11.,0.);
			vec3 origin = MODEL_MATRIX[3].xyz + mat3(MODEL_MATRIX) * vec3(VERTEX.x-petal.x,0.,VERTEX.z-petal.y);
			float angle = dot(origin.xz,vec2(17.48,5.43));
			float open = .43 + .19*sin(angle);
			float rise = max(0., VERTEX.y-.02);
			// Older blossoms are wider and sit closer to the waterline.
			VERTEX.xz += petal * (open+.26*sin(angle*2.))*smoothstep(.007,.061,rise);
			VERTEX.y = .003 + ripple + rise * (.98-.76*open) - .006*smoothstep(.04,.1,length(petal));
		}
	} else if (UV2.y > 1.5) {
		// Fixed shrubs skip wind in both passes. Restore the cutout UV.
		UV2.y -= 2.;
	} else if (UV2.x > .5) {
		// Use the gameplay camera in the shadow pass as well as in colour.
#if defined(CANOPY) || defined(GARDEN)
		float distance_to_eye = leaf_distance;
#else
		float distance_to_eye = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, p);
#endif
#ifdef CANOPY
		// Vary the spread and lean of each shared tree, anchored above its
		// collision cylinder. Keep wood and leaf bases attached.
		float branch_weight = smoothstep(2.35,7.2,local_point.z);
		vec2 phase = MODEL_MATRIX[3].xz * vec2(3.2,2.62);
		vec2 drift = sin(phase+.67*VERTEX.xz+.43*VERTEX.zx);
		VERTEX.xz += branch_weight * (.22*drift + .043*sin(phase)*VERTEX.xz);
		VERTEX.y += .18*branch_weight * (drift.x+drift.y);
#endif
#ifdef GROUND_BLADES
		if (UV2.x < 1.5) {
			// The source uses broad blades for distant shots. At ground
			// level, taper them around their bent midrib.
			vec2 offset = UV2 - vec2(1.,.5);
			float taper = .46 + .36*smoothstep(.01,.063,local_point.z);
			VERTEX.xz -= offset*taper*(1.-smoothstep(4.,10.,distance_to_eye));
			// Expose the soil inside the tree wells, even where the source
			// verge has continuous grass geometry.
			if (use_site_maps) {
				float root = textureLod(site_grounds, ground_uv(world_point), 0.).a;
				VERTEX.y -= .14 * (1. - smoothstep(.24, .49, root));
			}
		}
#endif
		// Only the animated offsets vanish at 62 m. Keep the static lean
		// and placement of roots at every distance in both passes.
		if (distance_to_eye < 62.) {
			float wave = TIME * 1.84 + dot(p.xz, vec2(.34,.21));
			float gust = sin(wave) + .45 * sin(wave * 1.61 + p.y * .53);
			float flutter = sin(6.9 * TIME + dot(p, vec3(4.1,2.8,2.7)));
			float strength;
			if (UV2.x < 1.5) {
				strength = smoothstep(.02,.105,local_point.z) * (.019*gust + .008*flutter);
			} else {
				float branch = smoothstep(1.5,11.0,local_point.z) * .095;
				strength = branch * gust;
				if (UV2.x > 2.5) {
					strength += (.007 + .012 * UV2.y) * flutter + .009 * gust;
				}
				strength *= FOLIAGE_SWAY;
			}
			vec3 offset = foliage_wind(.14) * strength * (1.0 - smoothstep(32., 62., distance_to_eye));
			VERTEX += transpose(mat3(MODEL_MATRIX)) * offset;
		}
	}
#endif
}

vec4 prop(int column) {
	return texelFetch(finishes, ivec2(column, row), 0);
}

vec3 ramp(float t) {
	vec2 pixel = vec2(16.5 + clamp(t, 0.0, 1.0) * 255.0, float(row) + 0.5);
	return textureLod(finishes, pixel / vec2(textureSize(finishes, 0)), 0.0).rgb;
}

float hash(vec3 p) {
	vec3 q = fract(p * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Interpolated volume noise. Attenuate octaves shorter than a screen pixel.
float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 u = smoothstep(0.0, 1.0, fract(p));
	vec2 a = mix(vec2(hash(i), hash(i + vec3(0,0,1))),
				 vec2(hash(i + vec3(1,0,0)), hash(i + vec3(1,0,1))), u.x);
	vec2 b = mix(vec2(hash(i + vec3(0,1,0)), hash(i + vec3(0,1,1))),
				 vec2(hash(i + vec3(1,1,0)), hash(i + vec3(1,1,1))), u.x);
	vec2 c = mix(a, b, u.y);
	return mix(c.x, c.y, u.z) - 0.5;
}

float pattern_noise(vec3 p, float detail, float rough, float distortion) {
	vec3 span = fwidth(p);
	float footprint = max(span.x, max(span.y, span.z));
	if (footprint > 1.4) {
		return 0.5;
	}
	if (distortion > 0.0) {
		p += distortion * vec3(grain(p + 7.3), grain(p + 31.2), grain(p + 80.1));
	}
	float total = 0.0;
	float weight = 1.0;
	for (int i = 0; i <= 5; i++) {
		float keep = 1.0 - smoothstep(0.35, 1.4, footprint);
		total += weight * keep * grain(p) * clamp(detail + 1.0 - float(i), 0.0, 1.0);
		p *= 2.0;
		weight *= rough;
		footprint *= 2.0;
		if (footprint > 1.4 || float(i) >= detail) { break; }
	}
	return clamp(0.5 + 0.55 * total, 0.0, 1.0);
}

// Mikkelsen surface gradient in view space. No UV unwrap is needed for bump.
vec3 relief(vec3 point, vec3 normal, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy, normal);
	vec3 b = cross(normal, dx);
	float determinant = dot(dx, a);
	vec3 gradient = (dFdx(height) * a + dFdy(height) * b) * sign(determinant);
	gradient /= max(1e-11, abs(determinant));
	return normalize(normal - gradient / max(1.0, length(gradient) * 1.35));
}

vec3 flowing_point(vec3 p, float motion, float seconds) {
	if (motion > 1.5) {
		p.z += seconds * 0.76;
	} else if (motion > 0.5) {
		p.xy += seconds * vec2(0.056, -0.036);
	}
	return p;
}

#include "res://game/main/rendering/shaders/includes/sun.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/panorama.gdshaderinc"

uniform sampler2D pond : filter_linear_mipmap, repeat_enable;
uniform sampler2D fountain : filter_linear_mipmap, repeat_enable;
uniform sampler2D pool_hall : filter_linear_mipmap, repeat_enable;

// A daytime HDR capture already contains a blue sky and direct sunlight.
// At night keep its geometry, desaturate its light and soften solar glints.
// Only the captured radiance passes here. Live reflections are already lit.
vec3 captured_light(vec3 hdr, float indoors) {
	if (weather_air.z > 0.) {
		float grey = dot(hdr,vec3(.2126,.7152,.0722));
		vec3 diffused = vec3(.83,.91,1.) * grey / (1.+.35*grey);
		hdr = mix(hdr,diffused,weather_air.z*(.93-.6*indoors));
	}
	vec3 day = hdr * campus_light.rgb;
	if (campus_light.a <= 0.) { return day; }
	float value = dot(hdr, vec3(.2126, .7152, .0722));
	vec3 light = mix(vec3(value), hdr, mix(.22, .55, indoors));
	vec3 balance = mix(vec3(.105, .11, .125), vec3(.50, .43, .36), indoors);
	return mix(day, light * balance / (1. + .38 * value), campus_light.a);
}

// Static surrounding radiance for the pool, silver figures and their streams.
// The material and moving camera still determine the reflection per fragment.
vec4 local_light(vec3 ray, float roughness, float cover) {
	if (!use_site_maps) { return vec4(0.); }
	// A filtered mip simulates the wider reflection lobe on brushed metal.
	float level = clamp(8.0 + log2(max(0.01, roughness * roughness)), 0.0, 8.0);
	// Project the hall panorama onto the enclosing walls and glazed roof.
	// The directions here use Godot axes, so Y is up and Z is south.
	vec3 hall = vec3(world_point.x - 144.0, world_point.z - 2.05, 57.0 - world_point.y);
	if (abs(hall.x) < 12.8 && abs(hall.z) < 20.8 && hall.y > -2.0 && hall.y < 9.3) {
		vec3 bounds = vec3(12.8, ray.y > 0.0 ? 10.6 : 0.52, 20.8);
		vec3 travel = (bounds - sign(ray) * hall) / max(abs(ray), vec3(0.0001));
		float t = max(0.0, min(travel.x, min(travel.y, travel.z)));
		vec2 uv = panorama_uv(normalize(hall + ray * t), float(textureSize(pool_hall, 0).y));
		return vec4(captured_light(textureLod(pool_hall, uv, level).rgb, 1.), 1.0);
	}
	if (distance(world_point.xy, vec2(0.0, 87.0)) < 4.6 && world_point.z < 6.0) {
		vec2 uv = panorama_uv(ray, float(textureSize(fountain, 0).y));
		return vec4(captured_light(textureLod(fountain, uv, level).rgb, 0.), 1.0);
	}
	if (world_point.z < 0.2 && length((world_point.xy - vec2(44.33, 25.633)) / vec2(16.0, 6.0)) < 1.0) {
		// Account for parallax where the reflected ray hits the footbridge.
		float offset = 44.33 - world_point.x;
		if (ray.x * offset > 0.0) {
			vec3 hit = vec3(world_point.x, world_point.z, -world_point.y) + ray * (offset / ray.x);
			vec3 from_probe = hit - vec3(48.33, 0.58, -25.633);
			float weight = 1.0 - smoothstep(5.0, 7.0, abs(from_probe.z));
			ray = normalize(mix(ray, normalize(from_probe), weight));
		}
		vec2 uv = panorama_uv(ray, float(textureSize(pond, 0).y));
		return vec4(captured_light(textureLod(pond, uv, level).rgb, 0.), 1.0);
	}
	// Extend the courtyard capture to nearby glazing, rails and stone.
	// Limit its influence at the perimeter and on rough, diffuse surfaces.
	float court = 1.0 - smoothstep(18.0, 40.0, distance(world_point.xy, vec2(0.0, 84.8)));
	if (court > 0.0 && roughness < 0.5 && world_point.z < 20.0) {
		vec2 uv = panorama_uv(ray, float(textureSize(fountain, 0).y));
		vec3 light = textureLod(fountain, uv, level).rgb;
		return vec4(captured_light(light, 0.), court * (1.0 - smoothstep(0.28, 0.5, roughness)));
	}
	// Warm floor bounce and a cooler ceiling give curved metal a readable
	// gradient under cover where no local panorama is available.
	vec3 room = mix(vec3(0.095, 0.064, 0.043), vec3(0.31, 0.32, 0.34),
			smoothstep(-0.35, 0.5, ray.y));
	float indoors = campus_light.a > 0. ? room_at(vec3(world_point.x, world_point.z, -world_point.y)) : 0.;
	return vec4(captured_light(room, indoors), cover * 0.96);
}
