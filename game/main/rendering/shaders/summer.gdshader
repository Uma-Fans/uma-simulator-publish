shader_type sky;

uniform sampler2D panorama : filter_linear, repeat_enable;
// Only the academy supplies the orbit. Races and offline captures can
// still use the unmodified afternoon panorama.
uniform vec3 solar_direction = vec3(-.470074, .74127, .479113);
uniform vec3 sky_weights = vec3(-1., 0., 0.);

#include "res://game/main/rendering/shaders/includes/panorama.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/clouds.gdshaderinc"

float stars(vec3 ray) {
	// Project the upper hemisphere without a longitude seam or polar pinch.
	vec2 p = 149. * ray.xz / (1. + max(0., ray.y));
	vec3 h = fract(floor(p).xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	h = fract((h.xxy + h.yzz) * h.zyx);
	float d = length(fract(p) - .18 - .64 * h.xy);
	float brightness = smoothstep(.973, 1., h.z);
	return brightness * (1. - smoothstep(.01, .10 + .055 * brightness, d));
}

vec3 daylight_sky(vec3 ray, vec2 uv, float horizon, out float cloud) {
	// Align the HDR disc (0.595, 0.233) with the moving key. Compress
	// the upper sky toward the zenith as the disc approaches the horizon.
	vec2 sun_uv = panorama_uv(solar_direction, 2048.);
	uv.x += .595 - sun_uv.x;
	uv.y += (.2334 - sun_uv.y) * min(1., uv.y / sun_uv.y);
	vec3 photo = textureLod(panorama, uv, 0.).rgb;
	vec3 day = min(photo * 2.65, vec3(45.));
	float value = dot(photo, vec3(.2126, .7152, .0722));
	cloud = smoothstep(.30, 1.15, value);
	if (sky_weights.x >= 1.) { return day; }
	float facing = max(0., dot(ray, solar_direction));
	// Let low clouds pick up the light long after the sun crosses the horizon.
	vec3 horizon_color = solar_direction.x > 0. ? vec3(1.42, .71, .42) : vec3(1.66, .53, .21);
	vec3 sunset = mix(vec3(.098, .124, .29), horizon_color,
			clamp(.54 * horizon + .81 * pow(facing, 4.), 0., 1.));
	sunset *= .68 + .56 * cloud;
	sunset += vec3(1., .48, .13) * min(35., value) * pow(facing, 60.);
	return mix(sunset, day, sky_weights.x);
}

vec3 academy_sky(vec3 ray, vec2 uv, bool reflection) {
	float twilight = sky_weights.y;
	float night = sky_weights.z;
	float horizon = pow(1. - max(0., ray.y), 3.);
	float cloud = 0.;
	vec3 sky = vec3(0.);
	// The projected photograph also supplies clouds during twilight.
	// At full night neither the disc nor those clouds contribute.
	if (twilight > 0. || night < 1.) {
		sky = daylight_sky(ray, uv, horizon, cloud);
		if (twilight >= 1.) { return sky; }
	}
	// Recover the original cloud scale when the sun drops out of view.
	// Never project the sun in the photograph onto the night dome.
	if (night > 0.) {
		vec2 cloud_uv = uv + vec2(.46836, 0.);
		vec3 clouds = textureLod(panorama, cloud_uv, 0.).rgb;
		float grey = dot(clouds, vec3(.2126, .7152, .0722));
		cloud = mix(cloud, smoothstep(.34, 1.38, grey), night);
	}
	float moon = max(0., dot(ray, -solar_direction));
	vec3 midnight = mix(vec3(.008, .016, .039), vec3(.084, .133, .216), horizon);
	midnight += cloud * vec3(.031, .041, .059) * (.40 + horizon + pow(moon, 7.));
	midnight += vec3(.31, .39, .55) * (pow(moon, 70.) * .25 + pow(moon, 1100.) * .58);
	if (!reflection) {
		if (night > 0.) {
			float clear = smoothstep(.055, .30, ray.y) * (1. - .92 * cloud) * (1. - pow(moon, 26.));
			midnight += vec3(.77, .87, 1.) * stars(ray) * clear * night;
		}
		float disc = 1. - smoothstep(.014, .017, length(ray + solar_direction));
		midnight += vec3(3.4, 3.7, 4.0) * disc * (1. - .60 * cloud);
	}
	return mix(midnight, sky, twilight);
}

void sky() {
	vec2 uv = panorama_uv(EYEDIR, float(textureSize(panorama, 0).y));
	vec3 radiance;
	if (sky_weights.x < 0.) {
		uv.x += .46836;
		radiance = textureLod(panorama, uv, 0.).rgb * 2.65;
	} else {
		radiance = academy_sky(EYEDIR, uv, AT_CUBEMAP_PASS);
	}
	radiance = cloud_layer(radiance, EYEDIR, solar_direction);
	COLOR = min(vec3(AT_CUBEMAP_PASS ? 6.0 : 45.0), radiance);
}
