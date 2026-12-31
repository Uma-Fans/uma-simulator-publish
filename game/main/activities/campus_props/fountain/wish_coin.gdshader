shader_type spatial;
render_mode depth_draw_always;

// The same die is struck into both faces. Work in coin radii so the
// letter and horseshoe stay centred when the hand scales during a blend.
varying vec2 face;
varying flat float side;

void vertex() {
	side = abs(NORMAL.y);
	face = VERTEX.xz / 0.023;
	if (NORMAL.y < 0.) {
		face.x = -face.x;
	}
	face = vec2(-face.y, face.x);
}

float stamp(float distance_to_edge, float aa) {
	return 1.0 - smoothstep(-aa, aa, distance_to_edge);
}

void fragment() {
	vec2 p = face;
	float r = length(p);
	float angle = atan(p.y, p.x + 0.00001);
	float aa = max(.008, .54 * length(fwidth(p)));
	float height;
	float polish;
	if (side > .5) {
		// Raised rim, beaded border and a recessed warm bronze field.
		float rim = stamp(abs(r - .95) - .034, aa);
		float border = stamp(abs(r - .761) - .015, aa);
		float bead = length(vec2(r - .843, .11 * (fract(angle * 48. / TAU + .5) - .5)));
		float dots = stamp(bead - .028, aa);
		vec2 q = vec2(abs(p.x), p.y);
		float shoe = abs(length(vec2(q.x, max(0., q.y - .04))) - .49) - .088;
		shoe = max(shoe, -q.y - .349);
		float heel = max(abs(q.x - .49) - .129, abs(q.y + .342) - .047);
		float nail = min(length(q - vec2(.49, -.134)), length(q - vec2(.474, .165)));
		nail = min(nail, length(q - vec2(.32, .411)));
		float band = stamp(max(min(heel, shoe), .036 - nail), aa);
		// A flared T with cap and foot, in the centre of the shoe.
		float letter = max(q.x - .065 - .19 * max(q.y, 0.), abs(q.y) - .258);
		letter = min(letter, max(q.x - .309, abs(q.y + .228) - .067));
		letter = min(letter, max(q.x - .184, abs(q.y - .234) - .044));
		float motif = max(stamp(letter, aa), band);
		polish = max(max(rim, border), max(dots, motif));
		height = .00038 * (rim + border + dots) + .00054 * motif;
	} else {
		// Fluted edge. Fade the fine grooves before they alias in wide shots.
		float groove = cos(96. * angle) * (1. - smoothstep(.025, .095, aa));
		polish = .61 + .31 * groove;
		height = .000074 * groove;
	}
	// Perturb the metal normal from the height of the relief in metres.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 u = cross(dy, NORMAL);
	vec3 v = cross(NORMAL, dx);
	float det = dot(dx, u);
	vec3 slope = u * dFdx(height) + v * dFdy(height);
	NORMAL = normalize(NORMAL - sign(det) * slope / max(abs(det), 1e-12));
	float distant = smoothstep(.045, .19, aa);
	polish = mix(polish, .82, distant);
	// Fine radial brushing catches a travelling highlight on each turn.
	float beam = dot(NORMAL, normalize(vec3(-.39,.18,.9))) + .18*face.x - .09*face.y;
	float shine = exp(-pow(abs(beam - .76) * 10., 2.)) * (1.-distant);
	ALBEDO = mix(vec3(.26, .055, .005), vec3(.96, .51, .093), polish);
	ROUGHNESS = mix(.43, .225, polish);
	METALLIC = .64;
	// Draw solid metal after the pool samples its refraction buffer.
	// Otherwise the airborne disk also occludes a patch of the pool bed.
	ALPHA = 1.;
	EMISSION = ALBEDO * (.27 + .23 * polish + .76 * distant + 1.18 * shine);
}
