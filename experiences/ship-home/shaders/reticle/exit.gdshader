// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/reticle/ink.gdshaderinc"

uniform float span;
uniform bool available;
uniform bool blocked;
varying vec2 strip;
varying flat vec2 across;

void vertex() {
	strip = VERTEX.xz;
	across = normalize(vec2(MODELVIEW_MATRIX[0].x, MODELVIEW_MATRIX[2].x));
}

void fragment() {
	vec2 p = strip;
	float px = ink_width(p);
	float half_span = .5 * span;
	// Ivory lift bars in the same gold as the host's boarding well.
	float bar = max(abs(p.y-half_span+.30) - .47, abs(abs(p.x)-.27));
	float arrow = stroke(vec2(abs(p.x), p.y+half_span), vec2(0.), vec2(.57, .62));
	float shaft = stroke(p, vec2(.0, half_span-1.), vec2(.0,-half_span+.24));
	vec3 hue = available ? HONEY : NEUTRAL;
	vec4 ink = enamel(vec4(0.), bar, max(.083, .71*px), hue, px);
	if (blocked) {
		// Keep the no-entry bar level throughout the camera orbit.
		vec2 q = p + vec2(.0, half_span * .74);
		float r = length(q);
		ink = enamel(ink, r, .72, ALERT, px);
		float bar_d = stroke(q, -.38*across, .38*across);
		ink = mix(ink, vec4(PEARL, 1.), brush(bar_d, max(.12, px), px));
	} else {
		float route = available ? min(shaft, arrow) : arrow;
		ink = enamel(ink, route, max(.123, .96*px), hue, px);
	}
	ALBEDO = native_color(ink.rgb);
	ALPHA = ink.a * (blocked || available ? 1. : .70);
}
