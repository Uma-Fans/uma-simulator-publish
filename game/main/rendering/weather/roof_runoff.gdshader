shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform vec4 runoff; // seconds, gutter fill, daylight, visibility range
uniform vec2 wind;
uniform float reach_down;
varying flat float fade;

void vertex() {
	vec3 lip = MODEL_MATRIX[3].xyz;
	float d = distance(lip,CAMERA_POSITION_WORLD);
	fade = 1. - smoothstep(.63*runoff.w,runoff.w,d);
	vec3 point = (VIEW_MATRIX * vec4(lip,1.)).xyz;
	if (fade > 0.) {
		float seed = fract(float(INSTANCE_ID)*.61803+.31);
		float period = 1.15 + 1.37*seed;
		float phase = runoff.x/period + 15.*seed;
		float age = fract(phase)*period;
		// Vary the release threshold at each source. A bead first hangs
		// from the edge, then accelerates under gravity with a little drift.
		float gate = fract(3.7*seed + floor(phase)*.414);
		float t = max(0.,age-.15);
		float fall = 4.905*t*t;
		fade *= smoothstep(gate*.83,gate*.83+.14,runoff.y);
		fade *= smoothstep(.0,.14,age) * (1.-smoothstep(reach_down-.26,reach_down,fall));
		lip.xz += wind * (.046*t*t);
		lip.y -= fall;
		point = (VIEW_MATRIX * vec4(lip,1.)).xyz;
		float width = max(.008+.006*seed,d*.0035);
		point.xy += VERTEX.xy * vec2(width,width*1.35 + .106*t);
	}
	VERTEX = point;
}

void fragment() {
	vec2 q = UV*2.-1.;
	float head = 1.-smoothstep(.04,1.,length((q-vec2(0.,.28))*vec2(1.,1.41)));
	float streak = (1.-smoothstep(.0,.57,abs(q.x)))*smoothstep(-1.,.15,q.y)*(1.-smoothstep(.15,.8,q.y));
	ALBEDO = mix(vec3(.26,.34,.48),vec3(1.27,1.42,1.6),runoff.z);
	ALPHA = fade*(.44*head+.27*streak);
}
