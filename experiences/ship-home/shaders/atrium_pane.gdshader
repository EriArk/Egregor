// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, fog_disabled;

uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 pane;
varying vec3 to_eye;

void vertex() {
	pane = VERTEX;
	to_eye = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz - VERTEX;
}

void fragment() {
	vec3 v = normalize(to_eye);
	vec3 r = reflect(-v,vec3(0.,0.,1.));
	vec2 st = vec2(.5+atan(r.z,r.x+.00001)/TAU,.5+asin(clamp(r.y,-1.,1.))/PI);
	vec3 mirrored = textureLod(radiance,st,1.26).rgb;
	float edge = pow(1.-abs(v.z),3.);
	float dust = texture(grain, pane.xy*.61).b-.5;
	vec3 glass = vec3(.132,.394,.567)*(.57+.29*dust) + mirrored*mirrored*2.68;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(glass) : glass;
	ALPHA = .072 + .37*edge + .047*dust;
}
