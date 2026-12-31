shader_type spatial;
render_mode depth_draw_never, cull_disabled;

// The sparse map has one tilted tile per impression. Light the pressed
// centre and the ridge at the sides with the same sky as the path.
uniform vec4 observer;
uniform vec4 conditions; // exposed snow, shaded snow, mud, meltwater
uniform float refill;
varying flat vec4 stamp;
varying flat float strength;

void vertex() {
	stamp = INSTANCE_CUSTOM;
	float radius = distance(observer.xyz, MODEL_MATRIX[3].xyz);
	float nearby = 1. - smoothstep(.68 * observer.w, observer.w, radius);
	strength = nearby * clamp(1. - (refill - stamp.z), 0., 1.);
	if (strength <= 0.) { VERTEX = vec3(0.); }
}

void fragment() {
	vec2 p = (UV - .5) * vec2(4.8, -2.92);
	p.x *= sign(stamp.x);
	float pressure = abs(stamp.x);
	float arch = 1. - smoothstep(.0, .43, abs(p.y + .14));
	float sole = length(vec2((p.x - .14 * arch) / (.82 + .12 * p.y - .18 * arch),
			max(0., abs(p.y) - .48) * 2.24));
	float grit = sin(p.x * 19. + sin(p.y * 29.)) * sin(p.y * 32. + p.x * 8.);
	float groove = smoothstep(.1, .36, abs(fract(p.y * 5.4 - .36 * abs(p.x)) - .5));
	float edge = sole + .055 * grit;
	float inside = 1. - smoothstep(.76, 1.09, edge);
	float lip = smoothstep(.77, 1., edge) * (1. - smoothstep(1., 1.36, edge));
	float damp = conditions.z;
	vec3 fill = vec3(.067,.026,.009) * (.77 + .34 * groove + .22 * grit);
	vec3 rim = vec3(.21,.105,.043);
	float gloss = .48;
	if (stamp.w > .0) {
		float cover = mix(conditions.x, conditions.y, stamp.y);
		float powder = smoothstep(.04, .46, cover);
		float thaw = smoothstep(.02, .45, stamp.w - cover) * conditions.w;
		damp = smoothstep(.002, .10, cover);
		fill = mix(vec3(.075,.093,.103), vec3(.39,.49,.61), powder);
		fill *= (.72 + .28 * groove) * (1. - .31 * pressure - .24 * thaw);
		rim = mix(vec3(.34,.38,.39), vec3(.82,.89,.95), powder);
		gloss = mix(.19,.71,powder) * (1. - .46 * thaw);
	} else {
		// Damp earth spreads out sideways with repeated traffic.
		inside = max(inside, .57 * pressure * (1. - smoothstep(.7, 1.85, edge)));
	}
	ALBEDO = mix(fill, rim, lip);
	ROUGHNESS = gloss;
	SPECULAR = .32;
	ALPHA = strength * damp * (.49 + .42 * pressure) * max(inside, lip * .56);
}
