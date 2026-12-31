// Store material id, height and slope in the linear orthographic render target.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 pool_min;
uniform vec2 pool_max;
uniform float row_override = -1.0;
varying vec3 world;
varying flat float row;
varying float sun;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	row = row_override >= 0.0 ? row_override : round(UV.x);
	sun = dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), normalize(vec3(-0.6, 1.0, -0.7)));
}

void fragment() {
	// Cut away the roof just above the indoor basin. Leave its outer eaves intact.
	if (world.y > 2.35 && all(greaterThan(world.xz, pool_min)) && all(lessThan(world.xz, pool_max))) {
		discard;
	}
	ALBEDO = vec3(row / 1024.0, (world.y + 12.0) / 128.0, sun * 0.5 + 0.5);
}
