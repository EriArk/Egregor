// SPDX-License-Identifier: GPL-3.0-or-later
// One local glaze, fed by the district clock. The nine Pier 03 finishes
// share the village's grain. Alpha is an authoring tag, never coverage.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D wood : repeat_enable, filter_linear_mipmap;
uniform vec4 linen : source_color;
uniform vec4 guild : source_color;
uniform vec4 foliage : source_color;
uniform float daylight = 1.0;
uniform int supper = 0;
uniform vec3 air = vec3(0.0); // seconds, wind strength, rain
varying flat int finish;
varying flat int tag;
varying vec3 dye;

void vertex() {
	finish = int(round(UV2.x));
	tag = int(round(COLOR.a * 255.0));
	dye = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	if (finish != 8) {
		if (tag == 250 || (finish == 3 && tag < 250)) {
			dye *= linen.rgb;
		} else if (tag == 251) {
			dye *= guild.rgb;
		}
	}
	if (finish == 5 && dye.g > dye.r) {
		dye = mix(dye, foliage.rgb * (.52 + .57 * dye.g), .69);
	}
	// Both faces of a seam share the same weight. Slats, hanging rods,
	// cloth fastenings and the mouth of the spout remain fixed.
	if (finish == 3 && tag < 250) {
		float weight = COLOR.a * COLOR.a * air.y;
		VERTEX.z += weight * .043 * sin(air.x * 2.71 + VERTEX.x * 5.8 - VERTEX.y * 4.2);
		VERTEX.y += weight * .012 * cos(air.x * 3.7 + VERTEX.x * 3.8);
	} else if (tag == 253 && finish == 4) {
		float lift = smoothstep(1.88, 2.25, VERTEX.y);
		VERTEX.x += lift * .035 * sin(air.x * 1.64 - VERTEX.y * 5.);
	}
}

// Shadows passing behind the frosted kitchen window. UV is continuous
// across the original mullions, with a second place lit for supper.
float kitchen(vec2 p) {
	float t = air.x * .64;
	float centre = .5 + .69 * sin(t) + .06 * sin(t * 3.);
	vec2 head = (p - vec2(centre, .63 + .06 * cos(t * 4.))) * vec2(1., .76);
	float shadow = 1. - smoothstep(.096, .15, length(head));
	float shoulder = length((p - vec2(centre - .038, .16)) * vec2(1., .64));
	shadow = max(shadow, 1. - smoothstep(.19, .254, shoulder));
	float part = .096 + .074 * float(supper == 0);
	float fold = part + .152 * p.y * p.y + .013 * sin(air.x + p.y * 4.);
	float drape = smoothstep(.5 - fold, .52 - fold, abs(p.x - .5));
	return (1. - .46 * shadow) * (1. - .37 * drape);
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float up = (mat3(INV_VIEW_MATRIX) * n).y;
	float edge = 1. - clamp(dot(n, VIEW), 0., 1.);
	float rim = edge * edge * edge;
	vec3 grain = texture(wood, UV).rgb - .5;
	vec3 paint = dye * (1. + grain.b * .24);
	vec3 glow = vec3(0.);
	float rough = .72;
	float metal = 0.;
	float night = 1. - daylight;
	if (finish == 0) {
		paint *= 1. + grain.g * .76;
		rough = .6;
	} else if (finish == 1) {
		metal = .49;
		rough = .32;
		glow = dye * (.083 + .15 * rim);
	} else if (finish == 2 || finish == 8) {
		paint *= 1. + grain.g * .22;
		rough = .39;
		metal = .09;
		glow = dye * .084 * rim;
	} else if (finish == 3) {
		paint *= 1. + grain.g * .13;
		rough = .89;
	} else if (finish == 4) {
		// Milk glass on the kettle. A metal lip, handle, lid and ribs keep
		// the silhouette distinct even against a bright daytime sky.
		float bulb = tag == 252 ? 1. - .54 * edge : 1.;
		float heat = tag == 253 ? .73 + .16 * sin(air.x * 2.7 - UV.x * 5.) : 1.;
		paint *= .26;
		glow = dye * bulb * heat * mix(vec3(.81, .67, .50), vec3(1.51, 1.23, 1.), night);
		rough = .28;
	} else if (finish == 6) {
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
		float glint = smoothstep(-.26, .53, ray.y + grain.b * .27);
		float curtain = tag == 254 ? kitchen(UV) : 1.;
		paint *= .21 + .42 * daylight;
		vec3 stove = vec3(1., .49, .18) * (.76 + .13 * float(supper) + grain.g * .25);
		vec3 sky = vec3(.53, .83, .92) * (.09 + .12 * rim + .18 * glint);
		float sun = daylight * (tag == 254 ? .43 : .91);
		glow = mix(stove * curtain, sky, sun);
		rough = .23;
	}
	float rain = air.z * smoothstep(.09, .66, up);
	ALBEDO = paint * mix(.73, 1., smoothstep(-.89, .25, up)) * (1. - .23 * rain);
	ROUGHNESS = mix(rough, .24, rain);
	METALLIC = metal;
	EMISSION = glow + paint * (.041 + .048 * night);
}
