// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_add, depth_draw_never;
uniform float day = 1.;
uniform float age = 0.;
uniform vec3 fall;
varying float opacity;

void vertex() {
	vec3 arc = VERTEX-fall;
	float t = fract(UV2.x + age * (.93 + UV2.y*7.));
	vec3 p = fall + vec3(arc.x*t, 4.*arc.y*t*(1.-t), arc.z*t);
	vec4 q = MODELVIEW_MATRIX * vec4(p,1.);
	q.xy += UV*UV2.y*vec2(.67,1.);
	POSITION = PROJECTION_MATRIX * q;
	opacity = 1. - t*t;
}

void fragment() {
	float a = 1. - smoothstep(.25,1.,length(UV));
	ALBEDO = vec3(.61,.92,1.);
	ALPHA = a * opacity * (.38+.39*day);
}
