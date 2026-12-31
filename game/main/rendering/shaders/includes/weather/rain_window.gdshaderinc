float pane_exposure(vec3 p, vec3 n, out vec3 exterior) {
	// A pane can be double-sided or modelled as a thin box. Find its
	// exterior by probing the same lit and unlit rooms as falling rain.
	// The result (including the scrolling pattern) must not flip with VIEW.
	exterior = n;
	float gain = .11;
	if (use_site_maps) {
		float a = room_at(p+.88*n,true);
		float b = room_at(p-.88*n,true);
		if (min(a,b) > .55) { return 0.; }
		if (abs(a-b) > .43) {
			exterior = b > a ? n : -n;
			float windward = smoothstep(-.10,2.15,-dot(weather_wind,exterior.xz));
			vec2 outside = p.xz + .98 * exterior.xz;
			vec2 uv = (outside-map_frame.xy)/map_frame.z+.5;
			float overhang = textureLod(roof_height,uv,0.).r * 64. - p.y;
			gain = (.046+.954*windward) * (1.-.91*smoothstep(.42,1.5,overhang));
		}
	}
	return gain;
}
