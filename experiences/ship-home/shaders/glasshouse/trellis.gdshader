// SPDX-License-Identifier: GPL-3.0-or-later
// Echo Orchard finishes plus the two Lantern spindle conventions. Absolute
// hub-space centres travel in UV, leaving the frame and lamp cords still.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 bloom : source_color;
uniform float phase;
varying vec3 surface;
varying vec3 position;
varying float polish;
varying float radiant;

void vertex() {
	int coat = int(round(COLOR.a * 255.));
	if (coat >= 16) {
		bool vertical = coat >= 32;
		float angle = phase + TIME * (vertical ? -PI / 20. : PI / 12.);
		mat2 rotor = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		if (vertical) {
			VERTEX.xz = UV + rotor * (VERTEX.xz - UV);
			NORMAL.xz = rotor * NORMAL.xz;
		} else {
			VERTEX.yz = UV + rotor * (VERTEX.yz - UV);
			NORMAL.yz = rotor * NORMAL.yz;
		}
		coat = coat % 16;
	}
	if (coat == 5) {
		// Inside air. The colour and motion of a whole bough drift together.
		float flutter = sin(phase + TIME*PI/4. + VERTEX.y*.56 + VERTEX.x*.29);
		VERTEX.xz += vec2(.066,.044)*flutter;
	}
	position = VERTEX;
	vec3 pigment = pow(COLOR.rgb, vec3(2.2));
	if (coat == 8) pigment *= mix(vec3(.56), bloom, .72);
	float key = max(0., dot(NORMAL, normalize(vec3(.41,.85,-.62))));
	float rim = max(0., dot(NORMAL, normalize(vec3(-.64,.4,.61))));
	float reflected = max(0., -NORMAL.y);
	surface = pigment * (vec3(.17,.207,.329) + key*vec3(.95,.86,.71)
				+ rim*vec3(.43,.258,.17) + reflected*vec3(.225,.148,.104));
	polish = coat == 1 ? 1. : .28;
	radiant = .0;
	if (coat == 5) {
		surface += pigment*vec3(.3,.51,.27);
		polish = .05;
	} else if (coat == 3) {
		surface = mix(pigment, bloom, .27)*(.64 + key*.55 + rim*.21);
	} else if (coat == 11 || coat == 13) {
		surface = pigment*vec3(1.67,1.31,1.07);
		if (coat == 13) {
			float chase = .5 + .5*cos(phase + TIME*PI/3. + VERTEX.y*.63);
			surface = mix(pigment,bloom,.41)*(.87 + .72*chase*chase);
		}
		radiant = 1.;
	}
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float fresnel = pow(1. - clamp(dot(n, VIEW), 0., 1.), 3.);
	float glint = pow(max(0., 1. - abs(reflect(-VIEW,n).y-.12)), 14.);
	vec3 glimmer = fresnel*vec3(.061,.117,.198) + polish*glint*vec3(.22,.154,.068);
	float seam = dot(position,vec3(.214,.91,.05));
	float joint = 1. - smoothstep(.006,.04,abs(fract(seam)-.5));
	joint *= 1. - smoothstep(.03,.25,fwidth(seam));
	vec3 out_colour = surface*(1.-.107*joint*polish) + glimmer*(1.-radiant);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(out_colour,vec3(0.))) : out_colour;
}
