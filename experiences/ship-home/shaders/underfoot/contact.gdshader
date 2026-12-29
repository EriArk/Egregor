// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform sampler2D imprint : filter_linear_mipmap, repeat_disable;
uniform float side;
uniform float reach;
varying vec3 weight;
varying float coverage;

void vertex() {
	// Both instances have exactly the same surface frame. Read one
	// channel and one of two rows of baked hemisphere occlusion.
	float pick = fract(INSTANCE_CUSTOM.x*2.);
	weight = pick < .3333 ? vec3(1.,0.,0.) :
		(pick < .6667 ? vec3(0.,1.,0.) : vec3(0.,0.,1.));
	UV = VERTEX.xz / side + .5;
	UV.y = .5*(UV.y + step(.5,INSTANCE_CUSTOM.x));
	float d = length(MODELVIEW_MATRIX[3].xyz);
	coverage = 1. - smoothstep(.58*reach, reach, d);
	VERTEX.xz *= .71 + .29*coverage;
	VERTEX.y += .005;
}

void fragment() {
	ALBEDO = vec3(.012,.008,.022);
	ALPHA = .71 * coverage * dot(texture(imprint, UV).rgb, weight);
}
