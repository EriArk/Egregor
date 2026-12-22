// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float focus_distance=1700.;
varying float fade;
varying vec4 style;
varying float proximity;
void vertex(){
 style=INSTANCE_CUSTOM;
 vec4 centre=MODELVIEW_MATRIX[3];
 fade=1.-.96*smoothstep(.28,1.,abs(centre.z+focus_distance)/max(130.,focus_distance));
 proximity=1.-smoothstep(85.,965.,-centre.z);
 float size=mix(4.4,12.,proximity)+style.a*4.+step(.4,style.a)*3.;
 vec4 projected=PROJECTION_MATRIX*centre;
 projected.xy+=VERTEX.xy*(size/648.)*2.*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*projected.w;
 POSITION=projected;
}
void fragment(){
 vec2 p=UV*2.-1.;
 float d=abs(p.x)+abs(p.y);
 float strength;
 if(style.a>.9){
  // Settlements are hollow hexagonal seals, with faction-coloured rims.
  vec2 a=abs(p);
  float hex=max(a.x,.5*a.x+.866*a.y);
  strength=.88*(1.-smoothstep(.09,.14+fwidth(hex),abs(hex-.39)))+.14*exp(-4.*d);
 }else if(style.a>.6){
  // A spatial tear has two offset, broken lips.
  float seam=p.x+.42*p.y+.12*sin(4.3*p.y);
  strength=exp(-abs(abs(seam)-.13)*10.)*(1.-smoothstep(.36,.88,abs(p.y)));
 }else if(style.a>.38){
  float lobe=length(p)-.34-.11*sin(3.*atan(p.y,p.x+.001));
  strength=.58*exp(-abs(lobe)*7.)+.21*exp(-dot(p,p)*6.);
 }else{
  strength=(.285+.605*proximity)*(1.-smoothstep(.12,.26+fwidth(d),abs(d-.34)));
 }
 ALBEDO=OUTPUT_IS_SRGB?sqrt(style.rgb):style.rgb;
 ALPHA=fade*strength;
}
