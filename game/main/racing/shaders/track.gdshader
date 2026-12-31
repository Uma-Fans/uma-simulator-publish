shader_type spatial;
render_mode cull_disabled;

#include "res://game/main/rendering/shaders/includes/surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/summer_surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/weather/weather_finish.gdshaderinc"

uniform float half_width;

void fragment() {
	// UV.x selects the same finish as the academy oval. UV.y marks the
	// competition strip. UV2 carries metres across and along that strip.
	vec4 base = prop(0);
	vec4 optical = prop(1);
	vec4 info = prop(273);
	vec3 face = faceforward(NORMAL, -VIEW, NORMAL);
	vec3 wn = mat3(INV_VIEW_MATRIX) * face;
	vec4 land = vec4(1.);
	float margin = 0.;
	if (UV.y > .5) {
		margin = smoothstep(half_width - .60, half_width, abs(UV2.x));
		land.g -= .24 * margin;
		land.b -= .53 * margin;
	}
	if (info.x > 0.) {
		face = sample_finish(base, info, prop(272), prop(13).yzw, face, VERTEX, wn,
				vec3(0., 0., 1.), land, 0., int(prop(4).x), 0.);
	}
	if (UV.y > .5 && int(info.x) == EARTH) {
		// Harrow combs follow the bend. Fade them before they alias at speed.
		float phase = 64. * UV2.x + .7 * sin(UV2.y * 1.7) + 2. * grain(world_point * 5.);
		float resolved = 1. - smoothstep(.8, 3., fwidth(phase));
		base.rgb *= 1. + .075 * resolved * sin(phase);
	}
	float lane = UV.y > .5 ? 1.-margin : 0.;
	weather_finish(base, optical, face, faceforward(NORMAL,-VIEW,NORMAL), wn,
			vec3(0.), 1., int(info.x), lane, 0., mat3(VIEW_MATRIX), length(VERTEX), rain_seconds);
	NORMAL = face;
	ALBEDO = base.rgb * (1. - .09 * margin);
	ROUGHNESS = base.w;
	METALLIC = optical.x;
	SPECULAR = optical.y;
	IRRADIANCE = vec4(irradiance_at(sky_access(world_point, wn, 0.), wn), 1.);
}
