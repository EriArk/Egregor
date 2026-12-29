// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform int family;
uniform float age;
uniform float day;
uniform float rush;
varying float heat;
varying float glint;

void vertex() {
	float t = age + INSTANCE_CUSTOM.x*13.;
	float flex = UV2.y;
	if (family == 0 && flex > .01) {
		// The leading edge turns first. The distal half folds behind it.
		float side = sign(VERTEX.x);
		float angle = side*(.36 + .93*sin(t*39.-abs(VERTEX.x)*1.74-(1.-flex)*2.8));
		float s = sin(angle), c = cos(angle);
		mat2 hinge = mat2(vec2(c,s), vec2(-s,c));
		vec2 joint = vec2(.025*side, .017);
		VERTEX.xy = hinge*(VERTEX.xy-joint)+joint;
		NORMAL.xy = hinge*NORMAL.xy;
	} else if (family == 2) {
		float pulse = sin(t*5.2-VERTEX.y*7.);
		VERTEX.xz *= 1.+.19*pulse;
		VERTEX.xz += vec2(.35,.17)*min(0.,VERTEX.y)*sin(t*4.-VERTEX.y*8.);
		VERTEX.y *= 1.-.11*pulse;
	} else if (family == 5) {
		VERTEX.x += flex * .025 * sin(t*13.+VERTEX.z*6.);
	}
	heat = INSTANCE_CUSTOM.y;
	glint = .5+.5*sin(t*8.62);
}

void fragment() {
	if (!FRONT_FACING) { NORMAL *= -1.; }
	float edge = 1. - clamp(dot(NORMAL,VIEW), 0., 1.);
	vec3 colour = COLOR.rgb;
	if (family == 6) {
		colour = mix(vec3(.079,.026,.08), colour, heat);
	} else if (family == 4) {
		colour += vec3(.39,.16,.28) * edge * glint;
	}
	ALBEDO = colour;
	ROUGHNESS = family == 0 || family == 1 ? .46 : .17;
	METALLIC = family == 4 ? .31 : .08;
	EMISSION = colour * (.14 + heat * (.27 + .44*edge*edge + UV2.x * (1.23+glint*.52+1.-day+1.38*rush)));
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = sqrt(EMISSION)*.52;
	}
}
