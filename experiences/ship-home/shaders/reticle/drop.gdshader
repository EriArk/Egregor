// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/reticle/ink.gdshaderinc"

varying flat vec2 guide;

void vertex() {
	guide = INSTANCE_CUSTOM.gb;
	// The centre of each thin ribbon joins the two actual world points.
	// Face its width and the upper socket lamp towards the lens.
	vec4 eye = MODELVIEW_MATRIX[3];
	if (guide.y > .5) {
		eye.xy += VERTEX.xy;
	} else {
		eye += MODELVIEW_MATRIX[1] * VERTEX.y;
		eye.x += VERTEX.x;
	}
	POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
	float px = min(.19, max(.001, fwidth(UV.x)));
	vec3 lit = guide.x > .75 ? ALERT : (guide.x > .25 ? MINT : NEUTRAL);
	vec4 ink;
	if (guide.y > .5) {
		float d = length(UV-.5);
		float glow = 1. - smoothstep(.0,.49,d);
		ink = enamel(vec4(lit, glow), d, max(.124, 1.09*px), mix(lit, PEARL, .68), px);
	} else {
		ink = enamel(vec4(.0), abs(UV.x-.5), max(.039, .59*px), lit, px);
		ink.a *= mix(.93, .14, smoothstep(.6, .94, UV.y));
	}
	ALBEDO = native_color(ink.rgb);
	ALPHA = ink.a;
}
