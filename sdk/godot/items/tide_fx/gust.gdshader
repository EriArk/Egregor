// SPDX-License-Identifier: MIT
// Gust timing and lateral distribution ported from Small Magic 2.2.1,
// src/spells.js. Copyright (c) 2026 Patch. See SMALL_MAGIC_LICENSE.txt.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 delta;
uniform float spread;
uniform float travel;
uniform float power;
varying float opacity;
void vertex(){
 vec3 tangent=normalize(delta+vec3(0.,0.,.001));
 vec3 right=normalize(cross(tangent,vec3(.00001,1.,0.))+.00001);
 vec3 up=cross(right,tangent);
 float phase=UV2.y,side=UV2.x;
 float t=UV.x;
 float a=t*5.6+phase*6.283+travel*7.;
 float back=(1.-t)*(2.1+phase*2.)+.44*phase;
 vec3 p=delta-tangent*min(length(delta)*.96,back);
 float width=sin(t*3.14159)*(.017+phase*.027);
 p+=right*(side*spread+.36*sin(a))+up*(.4*cos(a)+phase-.45);
 vec3 eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
 VERTEX=p+normalize(cross(eye-p,tangent)+.00001)*width*(UV.y*2.-1.);
 opacity=sin(t*3.14159)*(.5+phase*.4);
}
void fragment(){
 ALBEDO=vec3(.71,1.,.91);
 ALPHA=opacity*power;
}
