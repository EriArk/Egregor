// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float opacity=1.;
varying vec4 tint;
void vertex(){
 float width=length(MODEL_MATRIX[0].xyz);
 vec4 centre=MODELVIEW_MATRIX[3];
 tint=INSTANCE_CUSTOM;
 tint.a*=opacity*smoothstep(.5,2.,-centre.z/width);
 POSITION=PROJECTION_MATRIX*(centre+vec4(VERTEX.xy*width,0.,0.));
}
void fragment(){
 vec2 p=UV*2.-1.;
 float r=dot(p,p);
 vec3 light=tint.rgb*tint.a*exp(-5.*r);
 ALBEDO=OUTPUT_IS_SRGB?light*2.6:light;
 ALPHA=1.-smoothstep(.57,1.,r);
}
