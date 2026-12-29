// SPDX-License-Identifier: GPL-3.0-or-later
// Depth-tested lens halos, plus a small population of drifting trackside
// sparks. One local batch, all positions are functions of the ride clock.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform float clock;
uniform float drive;
varying flat float moving;
varying float power;

void vertex() {
	vec3 p = VERTEX;
	moving = UV2.y;
	float size = UV2.x;
	power = COLOR.a;
	if (moving > .5) {
		float x = fract(p.z + clock * (.43 + .16 * COLOR.a));
		p.z = mix(-58., 64., x);
		power *= smoothstep(.0, .12, x) * (1. - smoothstep(.78, 1., x)) * drive;
		p.z += UV.x * size * (2. + 32. * drive);
	}
	vec3 at = (MODELVIEW_MATRIX * vec4(p, 1.)).xyz;
	at.xy += UV * size;
	if (moving < .5) at.z += size * .23;
	POSITION = PROJECTION_MATRIX * vec4(at, 1.);
}

void fragment() {
	float r = dot(UV, UV);
	float light = exp2(-7. * r) * .46 + exp2(-23. * r) * .62;
	if (moving > .5) {
		light = exp2(-2.84 * r) * (1. - smoothstep(.51, 1., r));
	} else {
		float line = 1. - smoothstep(.0, .039, abs(UV.y));
		light += .25 * line * pow(max(0., 1. - abs(UV.x)), 2.);
	}
	ALBEDO = COLOR.rgb;
	ALPHA = power * light;
}
