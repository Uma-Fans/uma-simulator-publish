shader_type spatial;
render_mode cull_disabled;
uniform vec2 weather_wind = vec2(0.);

// Pin the hoist to the mast. A second, shorter ripple breaks up the trailing edge.
void vertex() {
	float t = VERTEX.x + 0.5;
	float gust = min(1., length(weather_wind)*.21);
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.37,0.13)) - TIME*4.15;
	float crest = t*6.4 + phase - VERTEX.y*1.5;
	float wave = (.112*sin(crest) + .044*sin(crest*1.72+phase*.7)) * (1.+.53*gust);
	VERTEX.z += t*wave;
	VERTEX.y += t*(0.034*sin(crest) - 0.08*t);
	NORMAL = normalize(vec3(-wave-t*(0.7168*cos(crest)+0.4844*cos(crest*1.72+phase*0.7)),0.,1.));
}

void fragment() {
	vec3 cream = vec3(0.97,0.93,0.78);
	vec2 p = UV - vec2(0.48,0.5);
	float stripe = (p.x + p.y*0.228) * 1.65;
	float stroke = abs(fract(stripe/0.25+0.5)-0.5);
	float mark = max(max(abs(p.y)-0.265,abs(stripe)-0.336),(stroke-0.258)*0.25);
	float edge = min(abs(UV.x - 0.09)-0.021,abs(UV.x-0.938)-0.012);
	float d = min(edge,mark);
	float aa = max(fwidth(d),0.002);
	ALBEDO = mix(cream,COLOR.rgb,smoothstep(-aa,aa,d));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.96;
	BACKLIGHT = ALBEDO * 0.48;
}
