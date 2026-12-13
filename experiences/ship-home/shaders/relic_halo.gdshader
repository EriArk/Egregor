// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 ion:source_color;
uniform float power=0.;
void vertex(){
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
 vec2 p=UV*2.-1.;
 float d=length(p);
 float beam=exp(-abs(p.y)*65.)*.36+exp(-abs(p.x)*13.)*.13;
 float flicker=.94+.06*sin(2.*TIME+p.y*9.);
 ALBEDO=ion;
 ALPHA=(.64+power*.36)*flicker*(1.-smoothstep(.2,1.,d))*(beam+.67*exp(-d*4.));
}
