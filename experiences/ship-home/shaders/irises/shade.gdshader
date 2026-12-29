// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform sampler2D silhouettes : filter_linear_mipmap, repeat_disable;
uniform vec3 solar = vec3(.51,.81,-.28);
uniform float side = .86;
uniform float reach = 31.;
varying vec4 channel;
varying float opacity;

void vertex() {
	float d = length(MODELVIEW_MATRIX[3].xyz);
	float fade = smoothstep(.49,1.29,d)*(1.-smoothstep(.72*reach,reach,d));
	vec4 four = abs(vec4(.5,1.5,2.5,3.5)-INSTANCE_CUSTOM.x*4.);
	channel = vec4(1.) - step(vec4(.49),four);
	opacity = .74*fade*(.72+.28*max(.0,solar.y));
	UV = VERTEX.xz/side+.5;
	VERTEX.xz *= fade;
	VERTEX.y += .005;
}

void fragment() {
	ALBEDO = vec3(.012,.008,.022);
	ALPHA = opacity*dot(texture(silhouettes,UV),channel);
}
