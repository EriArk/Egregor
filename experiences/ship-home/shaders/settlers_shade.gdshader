// SPDX-License-Identifier: GPL-3.0-or-later
// Contact shadows work with the field sun's shadow maps switched off.
// Two strips meet on the curved lip between pad and survey ground.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 origin;
uniform vec2 facing;
uniform float contact;
uniform float opening;
uniform float wash;
uniform float clock;
uniform vec3 dust : source_color;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	vec2 d = ground - origin.xz;
	vec2 p = vec2(dot(d, vec2(facing.y, -facing.x)), dot(d, facing));
	vec2 axis = vec2(p.x, p.y + 1.97);
	float level = clamp(origin.y * .33, .0, 1.);
	float falloff = length(axis / vec2(2.27, 2.9));
	float shadow = (1. - smoothstep(.45 - .38 * level, 1.06 + .22 * level, falloff)) * (.62 - .41 * level);
	vec2 shoe = vec2(abs(p.x) - 1.31, abs(p.y + 1.519) - .641);
	float heel = (1. - smoothstep(.077, .298, length(shoe))) * contact;
	shadow = mix(shadow, .86, heel);
	float board = length(vec2(max(0., abs(p.x)-.47), max(0., abs(p.y-1.12)-.73)));
	shadow = max(shadow, opening * .54 * (1. - smoothstep(.0,.36,board)));
	vec3 colour = vec3(.016,.033,.054);
	if (wash > .001) {
		vec2 bell = vec2(abs(p.x)-1.39, abs(p.y + 1.8885)-1.2525);
		float dist = length(bell);
		float hot = wash * (1. - smoothstep(.04, .89, dist));
		colour += vec3(.18,.84,.9) * hot;
		shadow = max(shadow, hot * .6);
		float r = length(axis * vec2(1., .78));
		float pulse = .5 + .5 * sin(r*5.84-clock*10.49+sin(p.x*7.+p.y*3.)*.41);
		float sheet = smoothstep(1.48, 1.95, r) * (1. - smoothstep(1.95, 2.96, r));
		float veil = sheet * wash * (.24+.58*smoothstep(.0, .97, pulse));
		colour = mix(colour, dust, veil);
		shadow += .24 * veil;
	}
	ALBEDO = colour;
	ALPHA = min(.9,shadow);
}
