// SPDX-License-Identifier: GPL-3.0-or-later
// A single small, feathered contact patch shared by both shoes and the crate.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
varying vec2 deck;

void vertex() {
	deck = VERTEX.xz;
}

void fragment() {
	vec2 shoe = (vec2(abs(deck.x),deck.y) - vec2(.09,.034)) * vec2(7.,4.95);
	vec2 bag = (deck - vec2(.35,.055))*vec2(4.9,4.5);
	vec2 body = deck*vec2(2.6,3.1);
	float soles = .46*(1.-smoothstep(.12,1.,dot(shoe,shoe)));
	float crate = .52*(1.-smoothstep(.13,1.,dot(bag,bag)));
	float shade = .22*(1.-smoothstep(.0,1.,dot(body,body)));
	ALBEDO = vec3(.045,.026,.053);
	ALPHA = max(soles,crate) + shade;
}
