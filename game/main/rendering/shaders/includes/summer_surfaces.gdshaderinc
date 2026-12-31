// See summer_materials.py for the scan and finish assigned to each source row.
const int STONE = 1;
const int MASONRY = 2;
const int PAVING = 3;
const int ROAD = 4;
const int LAWN = 5;
const int EARTH = 6;
const int TIMBER = 7;
const int BARK = 8;
const int LEAF = 9;
const int BLADE = 10;
const int SHORE = 11;
const int ROOF = 12;
const int WINDOW = 13;
const int PAINT = 14;

uniform sampler2DArray site_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray site_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 soil_layer;
#if defined(CANOPY) || defined(GARDEN)
uniform sampler2D sprig : filter_linear_mipmap, repeat_disable;
uniform sampler2D cover : filter_linear_mipmap, repeat_enable;

// Farther out, the UV coordinates of a single blade no longer describe
// a whole cluster. A metre-scale projection stays fixed to the branches
// through the transition and breaks up the edges of the solid crowns.
vec2 cluster_plane(vec3 p) {
	return (p.xy + vec2(.47,-.73)*p.z) / 1.8;
}

vec4 leaf_cluster(vec2 blade, vec2 cluster, float dist, bool single, out float influence) {
	float fade = 1.-smoothstep(70., 124., dist);
	float close = single ? 1.-smoothstep(7.,13.,dist) : 0.;
	vec4 plant = vec4(1., .65, .5, .5);
	if (close < 1. && fade > 0.) {
		// Very oblique blades used to average into opaque green sheets.
		// Bound the footprint in the projection's long direction and
		// thin the outer sprays at mid range, where their shape is visible.
		float level = log2(max(1.,dist*.31));
		plant = textureLod(cover,cluster,level);
		// Keep gaps in the crown when leaf clusters fill less than a pixel.
		float mid = smoothstep(8.,18.,dist);
		float simplify = 0.;
#ifdef CANOPY
		vec2 range_m = detail_tier == 0 ? vec2(68.,92.) :
				(detail_tier == 1 ? vec2(40.,56.) : vec2(22.,36.));
		simplify = smoothstep(range_m.x, range_m.y, dist);
#endif
		vec2 primary = plant.rg;
		if (mid > 0. && simplify < 1.) {
			vec2 second = (local_point.zx + vec2(-.49,.48)*local_point.y)/1.94;
			vec4 side = textureLod(cover,second,level);
			plant.r = mix(plant.r,side.r,.45*mid);
			plant.g *= mix(1.,.14 + 1.57*side.g,mid);
		}
		if (simplify > 0.) {
			// One projection has more contrast than two averaged masks.
			// Match the original cutout coverage around the cover atlas
			// mean (.575) as mip filtering gradually narrows that gap.
			float contrast = min(.67, .40 + .005 * dist);
			primary.r = mix(.575, primary.r, contrast);
			primary.g *= mix(.85, .92, fade);
			plant.rg = mix(plant.rg, primary, simplify);
		}
		plant.r = smoothstep(.43+.115*mid, .88+.005*mid, plant.r);
	}
	if (close > 0.) {
		plant = mix(plant, texture(sprig,blade), close);
	}
	influence = fade;
	plant.r = mix(1.,plant.r,fade);
	return plant;
}
#endif

vec4 landscape(vec3 p) {
	if (!use_site_maps) { return vec4(1.); }
	vec2 uv = ground_uv(p);
	if (p.z > 2.0) { return vec4(1.0); }
	float extent = max(abs(uv.x-.5),abs(uv.y-.5));
	if (extent < .478) { return texture(site_grounds, uv); }
	// Farther afield a 25 cm survey covers every trunk along the
	// perimeter. The overlap hides the change in sampling pitch.
	vec2 town = (vec2(p.x,-p.y) - map_frame.xy) / map_frame.z;
	float edge = max(abs(town.x),abs(town.y));
	if (edge >= .5) { return vec4(1.); }
	vec4 verge = texture(site_verges, town+.5);
	if (extent >= .50) { return mix(verge,vec4(1.),smoothstep(.482,.5,edge)); }
	return mix(texture(site_grounds,uv),verge,smoothstep(.478,.50,extent));
}

// Major planes stay metric through mesh splits. Wood is projected along
// the Blender fibre in its own rest space. Shape-key water has separate UVs.
vec2 scan_plane(vec3 p, vec3 n, vec3 fibre, int kind) {
	vec3 axis = abs(n);
	if (kind == TIMBER) {
		vec3 across = cross(fibre, n);
		if (length(across) > .25) {
			vec3 plane = step(vec3(max(max(abs(across.x),abs(across.y)),abs(across.z))), abs(across));
			return vec2(dot(plane,p), dot(fibre,p));
		}
	}
	if (kind == BARK) {
		// Wrap the trunk cylindrically. On branches, use the major
		// plane to keep the bark from collapsing into horizontal lines.
		if (p.z < 3.35 && dot(p.xy,p.xy) < 1.15) {
			return vec2(atan(p.y,p.x) * (1.8 / TAU), p.z);
		}
		return axis.x > axis.y ? p.yz : p.xz;
	}
	if (axis.z > max(axis.x,axis.y)) { return p.xy; }
	return axis.x > axis.y ? p.yz : p.xz;
}

// Build the tangent basis from the projected metre coordinates. Preserve
// both mirrored and rotated instances and keep roughness linear.
vec3 perturb(vec3 vertex, vec3 n, vec2 coord, vec2 normal_xy, float gain) {
	vec3 dx = dFdx(vertex);
	vec3 dy = dFdy(vertex);
	vec2 a = dFdx(coord);
	vec2 b = dFdy(coord);
	vec3 tangent = dx * b.y - dy * a.y;
	vec3 bitangent = dy * a.x - dx * b.x;
	float handed = sign(a.x*b.y - a.y*b.x);
	vec3 t = tangent / max(length(tangent), 1e-10);
	vec3 v = bitangent / max(length(bitangent), 1e-10);
	vec3 slope = (normal_xy.x*t + normal_xy.y*v) * handed;
	return normalize(n + (slope-n*dot(n,slope)) * gain);
}

vec3 sample_finish(inout vec4 base, vec4 info, vec4 spec, vec3 fibre, vec3 face,
		vec3 vertex, vec3 wn, vec3 local_n, vec4 land, float seed, int mode, float grout) {
	int kind = int(info.x);
	float view_distance = -vertex.z;
	bool local = kind == TIMBER || kind == BARK;
	vec3 p = local ? local_point : world_point;
	vec3 n = local ? local_n : vec3(wn.x,-wn.z,wn.y);
	vec2 plane = scan_plane(p, n, fibre, kind);
	vec2 coord = plane * spec.y;
	if (local) {
		coord += vec2(seed, seed * 5.18);
	}
	if (kind == MASONRY) {
		// These scans include real mortar. The modelled gate bricks use an
		// unjointed mineral scan instead, so there is just one set of joints.
		coord.x *= .85;
	}
	vec4 colour = texture(site_albedo, vec3(coord, spec.x));
	vec3 detail = texture(site_relief, vec3(coord, spec.x)).rgb;
	vec3 reflectance = colour.rgb * (255.0 / 64.0);
	float value = dot(reflectance, vec3(.24,.66,.10));
	float variation = spec.z;
	float bump = spec.w;
	float relief_height = colour.a - .5;
	vec3 stain = vec3(1.0);
	float rough = detail.b;
	float broad = grain(world_point * vec3(.23,.23,.29));
	float fine = grain(world_point * 1.26);
	float lightness = .22*broad + .105*fine;
	if (kind == STONE || kind == MASONRY) {
		// Rain traces and a damp plinth respect gravity, independent of the
		// component or bay in which the material is used.
		float foot = 1.0 - smoothstep(.04,.64 + .20*fine, p.z);
		float streak = grain(p * vec3(10.5,10.5,.44));
		float rinsed = smoothstep(.03,.4,streak + .37*fine) * (1.0-abs(n.z));
		float soil = foot * (.32 + .25*fine) + rinsed * (.125+.16*foot);
#ifdef SCHOOL_BAYS
		// The arched bays in school.py share a 4.55 m storey. The lowest
		// glass identifies a studio, a standard window or an entrance.
		if (first_sill > 0. && abs(local_point.y) < .02 && abs(local_n.y) > .94) {
			bool studio = first_sill > 1.;
			bool ground = local_point.z < 4.55;
			bool door = first_sill > .7 && !studio && ground;
			float interval = studio ? 1.72 : 1.54;
			float width = studio ? .726 : (ground ? .97 : .634);
			float x = abs(local_point.x);
			float offset = ground && !studio ? x : min(x, abs(x-interval));
			float drop = (ground || studio ? first_sill : 1.19) - mod(local_point.z,4.55) - .14;
			if (!door && drop > 0.) {
				float edge = abs(offset-width-.075+.022*fine);
				float trail = (1.-smoothstep(.003,.065+.15*drop,edge)) * (.71+.63*streak);
				float drip = 1.-smoothstep(.01,.26+.15*streak,drop);
				float skirt = (1.-smoothstep(width+.05,width+.19,offset)) * drip;
				soil += (.47 * trail + .44 * skirt) * (1.-smoothstep(.02,.81+.31*fine,drop));
			}
		}
#endif
		soil = clamp(soil,0.,1.);
		stain = mix(vec3(1.), vec3(.44,.385,.31), soil);
		rough += .18*soil;
		if (kind == MASONRY) {
			float pointing = smoothstep(.18,.72,value + relief_height * -.55 - .86);
			reflectance = mix(vec3(value), reflectance, .35);
			stain *= mix(vec3(1.),vec3(.84,1.14,1.63),pointing);
		}
	} else if (kind == PAVING || kind == ROAD || kind == PAINT) {
		float edge = (1.0-smoothstep(.48,.80,land.b)) * (.75+.5*fine);
		float wear = max(0.,.36+broad+fine*.21)*(1.-edge);
		float patches = smoothstep(.12,.35, fine*.6+broad);
		stain *= mix(vec3(1.),vec3(.77,.68,.53),edge*.57 + patches*.29);
		rough += .07*edge - .145*wear;
		lightness += patches*.066 + wear*.042;
		if (kind == ROAD) {
			vec2 grid = p.xy / vec2(10.61,13.13);
			vec2 cell = floor(grid);
			vec2 rand2 = vec2(hash(vec3(cell,1.)), hash(vec3(cell,17.)));
			vec2 width = .38+vec2(.73,1.38) * fract(rand2.yx*26.3);
			vec2 repair = (fract(grid)-.25-rand2*.5) * vec2(10.61,13.13);
			vec2 margin = abs(repair) - width + fine*.048 + relief_height*.012;
			float rim = max(margin.x, margin.y);
			float patch = (1.-smoothstep(-.019,.019,rim)) * step(.4,hash(vec3(cell,7.)));
			lightness -= (.16+.13*rand2.x+.17*smoothstep(-.05,.0,rim))*patch;
			rough += .06*patch;
			// Concrete gutters at the inner edge of the four perimeter
			// roads. Match the actual asphalt bounds in districts.perimeter.
			vec2 lip = vec2(abs(p.x)-245.,abs(p.y-130.5)-295.);
			float shoulder = max(lip.x,lip.y);
			if (use_site_maps && shoulder >= -.001 && shoulder < .58 && p.z < .021 && n.z > .9) {
				float along = lip.x > lip.y ? p.y : p.x;
				float aa = min(.05, max(.004,fwidth(shoulder)));
				float gutter = 1.-smoothstep(.235-aa,.235+aa,shoulder+.009*fine);
				float gap = abs(fract(along/1.5+.5)-.5) * 1.5;
				float joint = (1.-smoothstep(.0,.016+aa,gap)) * min(1.,.016/aa);
				float damp = 1.-smoothstep(.013,.095,abs(shoulder-.248+.014*fine));
				info.yzw = mix(info.yzw,vec3(.248,.234,.205)*(.96-.35*joint),gutter);
				stain *= 1.-(.34+.17*fine)*damp;
				bump *= 1.-.38*gutter;
				rough = mix(rough,.72+.1*fine,gutter);
			}
			// Worn wheel paths on the avenue's approach road.
			if (use_site_maps && p.y < -6. && p.y > -21.72 && abs(p.x) < 245.) {
				float lane = abs(mod(p.y+13.86,3.93)-1.965);
				float tyre = 1.-smoothstep(.035,.49,abs(lane-.78+.11*broad));
				rough -= tyre*.09;
				lightness -= tyre*(.09+fine*.06);
			}
		} else if (kind == PAINT) {
			float chip = smoothstep(.05, .28, .64 - value + .23*fine);
			stain *= mix(vec3(1.),vec3(.24,.27,.31),chip);
			rough = .85;
		} else if (use_site_maps && abs(p.x) <= 6. && p.y >= 0. && p.y <= 110. && p.z < .055 && n.z > .94) {
			// Flexible joints at the major breaks in the limestone walk.
			// The shallow channels follow the two lines of actual slot drains.
			float offset = abs(p.x)-(p.y < 58. ? 5.82 : 4.91);
			float channel = 1.-smoothstep(.044,.081,abs(offset)+.009*fine);
			float seam = abs(mod(p.y+4.5,9.)-4.5);
			float span = max(.002,fwidth(p.y));
			float line = (1.-smoothstep(.005-.5*span,.006+.5*span,seam))*min(1.,.013/span);
			float dirt = max(channel,1.-smoothstep(.0,.061, seam));
			lightness -= .48*line + (.185+.14*fine)*dirt;
			rough += .07*dirt;
		}
	} else if (kind == LAWN || kind == EARTH) {
		float dry = smoothstep(-.31,.38,broad+fine*.48 + (land.g-.55)*.55);
		stain = mix(vec3(.685,.82,.69),vec3(1.34,1.03,1.0),dry);
		if (kind == LAWN) {
			float edge = smoothstep(.34,.48,land.b + .05*fine) * (1.-smoothstep(.50,.63,land.b));
			float root = 1.-smoothstep(.31,.61,land.a+fine*.23);
			float bare = max(root,edge * smoothstep(-.15,.31,fine+broad*.33));
			float cut = sin(1.52*p.x + .31*p.y + .37*broad);
			lightness += .055*cut + .17*fine;
			// Shift to exposed earth around the roots, with a ragged margin
			// at the edge of planting beds.
			if (bare > .01) {
				vec3 soil = texture(site_albedo, vec3(p.xy*soil_layer.y, soil_layer.x)).rgb * 3.984375;
				reflectance = mix(reflectance, soil, bare);
				info.yzw = mix(info.yzw, vec3(.127,.078,.039), bare);
			}
			stain *= .87 + .13*land.g;
			reflectance = mix(vec3(value), reflectance, .53);
		}
	} else if (kind == TIMBER) {
		lightness = (seed-.5)*.098;
		reflectance = mix(vec3(value), reflectance, .18);
	} else if (kind == BARK) {
		float root = 1.0 - smoothstep(.1,.9 + .3*fine,p.z);
		lightness += (seed-.5)*.26 - .29*root;
		stain *= mix(vec3(.91,1.02,1.09),vec3(.75,1.03,.72), root);
	} else if (kind == SHORE) {
		float damp = 1.0 - smoothstep(.12, .35 + .09*fine,p.z);
		stain *= mix(vec3(1.),vec3(.39,.50,.46),damp);
		rough *= 1.0 - damp*.6;
	} else if (kind == ROOF) {
		// Standing seams and faint, uneven oxidation across the metal.
		float seam = abs(fract(plane.x/.485)-.5);
		float aa = max(.003, fwidth(plane.x)/.485);
		float joint = (1.-smoothstep(.003,.008+aa,seam)) * (1.-smoothstep(.013,.11,aa));
		lightness = lightness*.77-.22*joint;
		rough += .045*broad+.13*joint;
	}
	// The scan supplies mineral grain, not a new set of paving seams.
	vec3 tint = info.yzw;
	if (mode == 2 && kind != MASONRY) {
		tint = mix(tint, base.rgb * .73, .58 + .42*grout);
	}
	vec3 gain = mix(vec3(1.), reflectance, variation);
	base.rgb = tint * stain * clamp(gain, vec3(.24), vec3(2.24)) * (1.0 + lightness + .09*relief_height);
	base.w = clamp(mix(base.w, rough, kind == TIMBER ? .23 : .54) + .11*grout, .16,.98);
	vec2 slope = detail.xy * 2.0 - 1.0;
	float fade = 1.0 - smoothstep(24.,56.,view_distance);
	return perturb(vertex, face, coord, slope, bump * fade * (1.0 - .66*grout));
}

vec3 foliage(inout vec4 base, vec4 info, vec4 land, float seed, vec3 face,
		mat3 to_view) {
	float group = grain(world_point*.83);
	float patch = grain(world_point*.23);
	float dry = smoothstep(-.32,.32,patch+.41*group+.36*(seed-.5));
	vec3 hue = mix(vec3(.74,.87,.91),vec3(1.32,1.03,.64),dry);
	vec3 tint = info.yzw * hue * (1.0+.37*group+.19*(seed-.5));
	if (info.x == float(BLADE)) {
		float tip = smoothstep(.0,.092,local_point.z);
		tint *= mix(vec3(.21,.32,.18),vec3(.9,1.08,.86),tip) * (.81+.19*land.g);
		face = normalize(mix(face, to_view[1], .57));
		base.w = .77;
	}
	base.rgb = tint;
	return face;
}

#ifdef GROUND_BLADES
vec3 pond_flower(inout vec4 base, vec4 info, vec2 uv, float seed, vec3 face, vec3 vertex) {
	vec2 p = uv - vec2(uv.x < 9.5 ? 8. : 11., 0.);
	float radius = length(p);
	float angle = atan(p.y, abs(p.x)+.0001);
	float fleck = grain(world_point * 71.);
	if (uv.x < 9.5) {
		// Radiating veins, a thin sunlit lip and yellowing at older edges.
		float age = .5 + .5*sin(seed*13.21 + dot(local_point.xy,vec2(3.7,4.2)));
		float rim = smoothstep(.83,.994,radius+fleck*.092);
		float vein = smoothstep(.93,1.,cos(angle*17.+.82*radius+fleck*.34));
		vein *= (1.-smoothstep(.22,1.,fwidth(angle)*17.)) * smoothstep(.06,.29,radius);
		vec3 green = mix(vec3(.024,.112,.033),vec3(.162,.244,.031),age);
		base.rgb = mix(green,info.yzw,.29) * (.67+.37*radius+.17*fleck+.26*vein);
		base.rgb = mix(base.rgb,vec3(.27,.23,.044),rim*(.31+age*.49));
		base.w = .31+.09*fleck+.17*rim;
		return relief(vertex, face, .00046*vein-.0016*rim+.00029*fleck);
	}
	float bloom = smoothstep(.014,.17,local_point.z);
	float rib = .5+.5*cos(43.*angle+fleck*.77);
	float vein = smoothstep(.86,1.,rib) * (1.-smoothstep(.15,1.,fwidth(angle)*43.));
	bool pollen = base.g > base.b*2.;
	bool pink = base.g < .67*base.r;
	vec3 tip = pink ? vec3(.96,.165,.348) : vec3(1.,.887,.849);
	vec3 petal = mix(vec3(.979,.791,.579),tip,bloom);
	base.rgb = petal * (.36+.72*bloom+.17*radius/.104+.07*fleck-.097*vein);
	if (pollen) {
		base.rgb = vec3(.242,.179,.024);
	}
	base.w = .43 + .053*fleck;
	return relief(vertex,face,.00026*vein);
}
#endif

#ifdef GARDEN
// Distances across the fold and from the stem survive every instance
// transform. The bands are assigned by _garden_uv in summer_materials.py.
vec3 garden_leaf(inout vec4 base, vec4 profile, vec2 uv, float seed, vec3 face,
		vec3 vertex, float dist, out float coverage, out float transmission) {
	int band = int(round((-uv.x-2.) / 3.));
	float x = uv.x + 2. + float(band)*3.;
	float t = clamp(uv.y, 0., 1.);
	bool petals = band == 1 || band == 3;
	bool folded = band == 2 || band == 3;
	bool palm = band == 4;
	float close = 1.-smoothstep(4.,12.,dist);
	float age = .5 + .5*sin(seed*32.1 + dot(local_point, vec3(5.37,7.69,4.73)));
	float fleck = grain(world_point*68.);
	float side = abs(x);
	float fan = sin(PI*t);
	float rim = clamp(side/max(.06,fan),0.,1.);
	float rib = (1.-smoothstep(.016,.066+fwidth(x),side)) * (1.-smoothstep(.052,.31,fwidth(x)));
	float trace = t*10.-side*1.88-.45*x*x+.12*fleck;
	if (petals) {
		trace = 4.5*x/(.37+t) + .20*fleck;
	} else if (palm) {
		trace = 8.*x/(.42+fan);
	}
	float vein = smoothstep(.57,1.,cos(TAU*trace)) * (1.-smoothstep(.17,.56,fwidth(trace)));
	float edge = .95*pow(max(.001,fan),.68);
	if (folded) {
		// Round the corners of the four triangles cut for each rose petal.
		edge = petals ? .67*sqrt(max(.0,1.-pow(abs(2.*t-.98)/.91,2.))) : .77*fan;
	} else if (palm) {
		edge *= .77-.28*t;
	}
	edge += .042*fleck + (petals ? .018 : .028)*cos(99.*t);
	coverage = mix(1.,smoothstep(-.014,.014,edge-side),close);
	vec2 slope;
	if (petals) {
		// A velvety inner cup with a thin, slightly rolled translucent rim.
		float curl = smoothstep(.53,.98,t+.18*side);
		vec3 pigment = mix(base.rgb,vec3(1.,.83,.63),.22*(1.-t));
		vec3 lip = mix(pigment,vec3(1.,.88,.91),.18);
		base.rgb = mix(pigment,lip,curl) * (.38+.64*t+.12*age+.13*fleck-.084*vein);
		base.w = .49 + .07*fleck;
		slope = vec2(-.81*x,.62-t+.63*curl);
		transmission = .38+.36*t;
	} else {
		vec3 pigment = profile.yzw;
		vec3 young = mix(vec3(.50,.78,.82),vec3(1.26,1.04,.67),age);
		vec3 green = mix(pigment*young,vec3(.029,.115,.032),palm ? .44 : .14);
		float fibre = (.34*rib + .16*vein + .16*fleck) * close;
		base.rgb = green * (.51+.54*t+.14*rim+fibre);
		base.w = .48+.15*age-.084*rib;
		slope = vec2(-.51*x,.31-.59*t);
		transmission = .34+.37*t;
	}
	face = perturb(vertex,face,vec2(x,t),slope,close);
	return relief(vertex,face,(.00059*rib+.00023*vein+.00032*fleck)*close);
}
#endif
