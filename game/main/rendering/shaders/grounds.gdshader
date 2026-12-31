shader_type spatial;
render_mode cull_disabled;

varying vec3 world_point;
varying vec3 pigment;
uniform vec2 fade_metres;

#include "res://game/main/rendering/shaders/includes/daylight.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/sun.gdshaderinc"

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float dist = distance(origin, CAMERA_POSITION_WORLD);
	float visible = 1.0 - smoothstep(fade_metres.x, fade_metres.y, dist);
	VERTEX *= visible;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	world_point = vec3(p.x, -p.z, p.y);
	float phase = TIME * 1.84 + dot(p.xz, vec2(.34, .21));
	float wind = sin(phase) + .45 * sin(phase * 1.61 + p.y * .53) +
			.36 * sin(TIME * 6.9 + dot(p,vec3(4.1, 2.8, 2.7)));
	// Each clump has its own orientation, but shares the trees' wind direction.
	vec3 breeze = foliage_wind(0.) * UV.x * visible * wind;
	vec2 local = vec2(dot(breeze, MODEL_MATRIX[0].xyz), dot(breeze, MODEL_MATRIX[2].xyz));
	VERTEX.xz += local / max(.01, dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz));
	pigment = COLOR.rgb * INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 facing = faceforward(NORMAL, -VIEW, NORMAL);
	vec3 wn = mat3(INV_VIEW_MATRIX) * facing;
	vec3 shade = cover_and_shadow(-VERTEX.z, wn);
	vec4 ambient = sky_access(world_point, wn, shade.x);
	float shadow = 1. - .94 * shade.y;
	IRRADIANCE = vec4(irradiance_at(ambient, wn) / shadow, 1.);
	AO = shadow;
	AO_LIGHT_AFFECT = 1.;
	ALBEDO = pigment;
	if (weather_ground.x > 0. || weather_ground.z > 0.) {
		ALBEDO = weather_leaf(pigment, max(wn.y,.72), exposure_to_sky(shade.x), smoothstep(.0001,.0035,UV.x));
	}
	METALLIC = UV.y;
	NORMAL = facing;
	ROUGHNESS = .78 - .3 * UV.y;
	SPECULAR = .22;
	BACKLIGHT = ALBEDO * (UV.x > 0. ? .31 : .08);
}
