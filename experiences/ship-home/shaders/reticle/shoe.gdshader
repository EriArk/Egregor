// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/reticle/ink.gdshaderinc"

varying vec2 plate;
varying flat vec3 leg; // normalised extension, state, fault overlay

void vertex() {
	plate = VERTEX.xz;
	leg = INSTANCE_CUSTOM.rgb;
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	if (leg.z > .5) {
		eye = MODELVIEW_MATRIX[3];
		// Steep rejected faces can project outside the lens. In this
		// case show the warning at the other end of the same guide.
		// The contact itself stays tangential to its real triangle.
		vec4 clip = PROJECTION_MATRIX * eye;
		vec2 extent = vec2(PROJECTION_MATRIX[0][0], abs(PROJECTION_MATRIX[1][1]));
		if (any(greaterThan(abs(clip.xy) + extent, vec2(clip.w)))) {
			eye += MODELVIEW_MATRIX[1] * INSTANCE_CUSTOM.a;
			leg.z = 2.;
		}
		eye.xy += plate;
	}
	POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
	vec2 p = plate;
	float px = min(.20, ink_width(p));
	float r = length(p);
	vec4 sight = vec4(0.);
	if (leg.z > .5) {
		// A dark-backed, lens-facing cross identifies one specific foot.
		sight = vec4(vec3(.46,.063,.067), brush(r, .74, px));
		if (leg.z > 1.5) {
			sight = enamel(sight, abs(r-.81), max(.105, px), ALERT, px);
		}
		float fault = stroke(abs(p), vec2(0.), vec2(.40));
		sight = enamel(sight, fault, max(.147, 1.22*px), PEARL, px);
	} else {
		bool failed = leg.y > .75;
		bool locked = leg.y > .25 && !failed;
		vec3 lamp = failed ? ALERT : (locked ? MINT : NEUTRAL);
		float ring = failed ? 1.03 : .80;
		float width = max(failed ? .14 : .078, px*.86);
		sight = vec4(NAVY, brush(r, ring+.05, px) * (locked ? .81 : .63));
		float edge = abs(r-ring);
		if (failed) {
			edge = max(edge, .30-min(abs(p.x),abs(p.y)));
		}
		sight = enamel(sight, edge, width, lamp, px);
		if (locked) {
			// The luminous pool fits the .48 m sole inside the sight ring.
			sight.rgb += MINT * .31 * brush(r, .48, px);
			sight = mix(sight, vec4(PEARL, 1.), brush(r, max(.203, 1.51*px), px));
		} else if (!failed) {
			sight = mix(sight, vec4(NEUTRAL, .96), brush(abs(r-.28), .066, px));
		}
		// A broken outer scale fills clockwise from the hard stop.
		// A short leg and a long leg remain distinct at high pitch.
		if (!failed) {
			float arc = atan(p.x, -p.y+.00001);
			float arc_d = max(abs(r-1.13), abs(arc)-2.25);
			float level = 1.-smoothstep(-px, px, arc-mix(-2.25, 2.25, leg.x));
			sight = enamel(sight, arc_d, max(.052, .65*px),
					mix(vec3(.22,.34,.42), PEARL, level), px);
		}
	}
	ALBEDO = native_color(sight.rgb);
	ALPHA = sight.a;
}
