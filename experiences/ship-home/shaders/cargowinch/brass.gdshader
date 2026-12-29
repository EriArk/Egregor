// SPDX-License-Identifier: GPL-3.0-or-later
// Rigid groups use three columns of a deck-local transform. Their origins
// ride in w. Only the fall varies in length. Everything else moves on pins.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 part[48];
uniform vec3 stroke; // lever travel, luff angle, length of vertical rope
uniform vec3 paint;
uniform vec3 trim;
uniform float crest;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D stamps : repeat_disable, filter_linear_mipmap;

varying flat int finish;
varying vec3 stock;
varying vec3 shade;
varying float lay;

void vertex() {
	int group = int(round(UV2.x));
	int base = 3 * group;
	vec4 x = part[base];
	vec4 y = part[base + 1];
	vec4 z = part[base + 2];
	mat3 axle = mat3(x.xyz, y.xyz, z.xyz);
	stock = VERTEX;
	finish = int(round(COLOR.a * 255.));
	shade = COLOR.rgb;
	if (finish == 8) shade *= paint;
	if (finish == 9) shade *= trim;
	lay = UV.x;
	if (group == 4) {
		// Sweep the return around the *actual* contact arc, from the
		// tangent at three o'clock to the inclined top run of the jib.
		float delta = UV2.y * stroke.y;
		float c = cos(delta);
		float s = sin(delta);
		mat2 bend = mat2(vec2(c, s), vec2(-s, c));
		VERTEX.xy = bend * VERTEX.xy;
		NORMAL.xy = bend * NORMAL.xy;
		lay = stroke.z + .185 * (1.57079633 + stroke.y) * UV2.y;
	} else if (group == 8) {
		lay = stock.y * stroke.z;
	} else if (group == 2) {
		lay = stroke.z + .185 * (1.57079633 + stroke.y) + 4.35 - stock.x;
	}
	VERTEX = axle * VERTEX + vec3(x.w, y.w, z.w);
	NORMAL = normalize(axle * NORMAL);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float eye = clamp(dot(NORMAL, VIEW), 0., 1.);
	float edge = (1. - eye) * (1. - eye);
	vec3 ray = reflect(-VIEW, NORMAL);
	float horizon = 1. - smoothstep(.025, .17, abs(ray.y - .18));
	vec3 dye = shade;
	float rough = .54;
	float metal = .07;
	float shine = .08;
	float glow = .0;
	vec4 cut = texture(grain, (stock.xz + stock.y * vec2(.52, .78)) * .81) - .5;
	if (finish == 0) {
		vec2 cedar = texture(grain, UV * vec2(.88, .54)).rg - .5;
		dye *= 1. + .91 * cedar.r + .28 * cedar.g;
		rough = .62;
	} else if (finish == 1 || finish == 15) {
		// Bright nickel at the pins and a dark blue, coated objective.
		dye *= 1. + .24 * cut.b + .13 * cut.a;
		metal = .59;
		rough = .30 + .17 * cut.b;
		shine = .47;
		if (finish == 15) {
			rough = .17;
			dye += vec3(.11, .45, .52) * horizon + vec3(.08, .31, .49) * edge;
		}
	} else if (finish == 4 || (finish >= 10 && finish <= 13)) {
		glow = 1.16;
		if (finish >= 10 && finish <= 12) {
			float start = finish == 10 ? .0 : (finish == 11 ? .30 : .66);
			float stop = finish == 10 ? .30 : (finish == 11 ? .66 : .90);
			bool done = stroke.x >= stop;
			dye = done ? vec3(.26, 1., .68) : vec3(1., .59, .12);
			glow = stroke.x >= start ? 1.34 : .045;
			if (stroke.x < start) dye *= .42;
		}
		if (finish == 13 && stroke.x >= .928) dye = vec3(.29, 1., .71);
	} else if (finish == 6) {
		// Constant strand pitch, including at full reach. The two serving
		// bands move with the line rather than stretching up the jib.
		float fine = 1. - smoothstep(.004, .035, fwidth(lay));
		dye *= 1. + .19 * fine * sin(156. * lay + 18.85 * UV.y);
		float stripe = abs(fract(lay * 1.6) - .5);
		if (stripe < .055) dye *= vec3(.76, .24, .17);
		rough = .67;
	} else if (finish == 14) {
		float mark = texture(stamps, (UV + vec2(crest, 2.)) / vec2(8., 3.)).r;
		dye = mix(dye, vec3(1., .91, .64), mark);
		glow = mark * .38;
	} else if (finish == 2 || finish == 8 || finish == 9) {
		float wear = smoothstep(.26, .44, cut.b + .57 * cut.a);
		dye = mix(dye, vec3(.70, .44, .28), wear * .52);
		dye *= 1. + .22 * cut.g + .13 * cut.b;
		rough = .36 + .28 * wear;
		shine = .19;
	} else {
		dye *= 1. + .28 * cut.a + .35 * cut.g;
		rough = .77;
		metal = .0;
		shine = .03;
	}
	vec3 colour = OUTPUT_IS_SRGB ? dye : dye * dye;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .39;
	ALBEDO = colour * (glow >= 1. ? .12 : (OUTPUT_IS_SRGB ? .88 : 1.));
	EMISSION = colour * ((OUTPUT_IS_SRGB ? .13 : .19) + glow * (.68 + .28 * eye))
		+ mix(colour, vec3(.94, .93, 1.), .56) * shine * (.28 * edge + .29 * horizon);
}
