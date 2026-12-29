// SPDX-License-Identifier: GPL-3.0-or-later
// A single pass across the thin enamelled panes. The field's real
// stars and OuterPort provide the view through the glass.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;

uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 signal_tint : source_color;
varying vec3 point;
varying vec3 n;
varying vec3 eye;
varying vec3 stain;

void vertex() {
	point = VERTEX;
	n = NORMAL;
	eye = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz-point;
	stain = COLOR.rgb*COLOR.rgb;
}

void fragment() {
	vec3 v = normalize(eye);
	vec3 ray = reflect(-v,normalize(n));
	vec2 at = vec2(.5+atan(ray.z,ray.x+.00001)/TAU,.5+asin(clamp(ray.y,-1.,1.))/PI);
	vec3 reflected = textureLod(radiance,at,1.36).rgb;
	float glancing = pow(1.-clamp(abs(dot(n,v)),0.,1.),3.);
	float frost = texture(grain,(point.xz+point.y*.638)*.33).b-.5;
	float crown = smoothstep(3.,7.,point.y);
	vec3 tint = mix(stain,signal_tint,.135*crown)*(.711+.176*frost);
	tint += reflected*reflected*3.13+vec3(.019,.051,.11)*glancing;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(tint,vec3(0.))) : tint;
	ALPHA = .086+.084*crown+.263*glancing+.038*frost;
}
