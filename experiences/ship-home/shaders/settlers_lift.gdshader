// SPDX-License-Identifier: GPL-3.0-or-later
// Pressure bands run from each bell to the ground, shortening on contact.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform float clock;
uniform float power;

varying float u;

void vertex() {
	u = .5 - VERTEX.y;
}

void fragment() {
	float lip = clamp(dot(NORMAL, VIEW), 0., 1.);
	float trail = 1. - smoothstep(.03, 1., u);
	float rib = 1. - smoothstep(.0, .18, abs(fract(u * 3. - clock * 2.9) - .5));
	float haze = .063 + .12 * sin(clock * 8. + UV.x * 37.7 + u * 9.);
	ALBEDO = mix(vec3(.06,.69,.96), vec3(.68,1.,.87), trail);
	ALPHA = power * (trail * (.15 + .46 * trail + .24 * rib + haze) + .17 * rib * (1.-u)) * smoothstep(.04,.61,lip);
}
