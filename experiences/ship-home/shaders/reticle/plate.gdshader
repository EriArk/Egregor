// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/reticle/ink.gdshaderinc"

uniform sampler2D relief : repeat_disable, filter_linear_mipmap;
uniform bool accepted;
uniform float phase = 0.;
varying vec2 plan;
varying flat vec2 across;

void vertex() {
	plan = VERTEX.xz;
	across = normalize(vec2(MODELVIEW_MATRIX[0].x, MODELVIEW_MATRIX[2].x));
	// Compress the crown into a shallow relief above the socket plane.
	// Use a coarse mip to stop the outline folding over at low angles.
	vec2 uv = plan / 16. + .5;
	vec2 level = textureLod(relief, uv, 3.).rg;
	VERTEX.y += level.g * smoothstep(.5, .96, level.r) * .93;
}

void fragment() {
	vec2 p = plan;
	vec2 uv = p / 16. + .5;
	vec4 map = texture(relief, uv);
	float px = ink_width(p);
	float rim = max(.053, .72*px);
	// Filter the tiny rib ends separately from the roof and glazing.
	float d = 2.*textureLod(relief, uv, 1.55).r - 1.;
	float inside = smoothstep(-px, px, d);
	vec3 lamp = accepted ? MINT : vec3(1., .648, .238);
	vec3 tint = accepted ? vec3(.047, .701, .958) : vec3(.968, .32, .137);
	float wave = abs(p.y - 9. + 18.*phase);
	float scan = 1. - smoothstep(.0, 1.42, wave);
	float pulse = 1. - smoothstep(.0, .16, wave);
	float value = .015 + .67*smoothstep(.285, .865, map.b) + .22*map.g;
	float etched = min(1., map.a * 1.83);
	vec3 body = mix(NAVY, tint, value);
	body += lamp * (.14*scan + .095*pulse + .57*pow(1.-abs(d), 3.));
	body = mix(body, mix(PEARL, lamp, .39), etched*.82);
	float halo = 1. - smoothstep(.0, .68, abs(d));
	vec4 sight = vec4(mix(lamp, body, inside),
			(.58 + .25*etched)*inside + .33*halo);
	// Port and starboard edge lights stay inside the swept envelope.
	float side = max(abs(p.y)-2.84, 3.1-abs(p.x));
	float gaps = abs(fract(p.y * .84)-.5);
	float split = max(side, gaps - (accepted ? .45 : .245));
	float stripe = brush(split, .0, px) * brush(abs(d-.38), max(.057,.54*px), px);
	sight = mix(sight, vec4(lamp, .99), stripe);
	sight = enamel(sight, abs(d), rim, mix(lamp, PEARL, .57), px);

	// Pair of leading vanes ahead of the bow, with a bright tip.
	vec2 bow = vec2(abs(p.x), p.y+8.08);
	float front = stroke(bow, vec2(0.), vec2(1.28,.79));
	float rear = stroke(bow, vec2(.0,.61), vec2(.72,1.08));
	sight = enamel(sight, rear, max(.087, .78*px), lamp, px);
	sight = enamel(sight, front, max(.147, 1.07*px), PEARL, px);

	// Circle and check for a solution, diamond and exclamation for
	// every rejection, including those without an offending support.
	vec2 offset = p - vec2(.0, 1.22);
	vec2 q = vec2(dot(offset, across), dot(offset, vec2(-across.y, across.x)));
	float dial = accepted ? length(q)-1.04 : (abs(q.x)+abs(q.y)-1.37)*.7071;
	sight = mix(sight, vec4(NAVY, .93), brush(dial, .0, px));
	sight = enamel(sight, abs(dial), max(.063,.75*px), lamp, px);
	float mark;
	if (accepted) {
		mark = min(stroke(q,vec2(-.52,.01),vec2(-.14,.39)),
				stroke(q,vec2(-.14,.39),vec2(.55,-.39)));
	} else {
		mark = min(stroke(q,vec2(.0,-.53),vec2(.0,.03)), length(q-vec2(.0,.49)));
	}
	sight = mix(sight, vec4(PEARL, 1.), brush(mark, max(.144, 1.08*px), px));
	ALBEDO = native_color(sight.rgb);
	ALPHA = min(1., sight.a);
}
