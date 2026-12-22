// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/leaf_wind.gdshaderinc"
uniform vec3 light_filter=vec3(1.);
varying float pollen;
void vertex(){
 vec3 seed=INSTANCE_CUSTOM.xyz;
 pollen=INSTANCE_CUSTOM.w;
 float t=TIME*.72+seed.x*41.;
 float camera=length(MODELVIEW_MATRIX[3].xyz);
 float fade=smoothstep(.51,1.5,camera)*(1.-smoothstep(17.,29.,camera));
 if(pollen>.5){
  float glow=smoothstep(.12,.99,sin(t*1.47));
  VERTEX*=mix(.005,.013,seed.z)*glow*fade;
  VERTEX+=vec3(.52*cos(.93*t)+.16*sin(t*1.74),.21*sin(t*.94),.37*sin(.42*t));
 }else{
  float period=mix(7.31,10.61,seed.y);
  float u=fract(TIME/period+seed.x);
  float age=u*period;
  float phase=age*2.62+21.*seed.x;
  vec2 drift=(vec2(.25,.071)+.32*local_wind(MODEL_MATRIX))*age;
  vec2 x=vec2(cos(phase),sin(phase));
  vec2 y=vec2(-x.y,x.x);
  float pitch=.5+1.2*sin(phase*1.22);
  float size=mix(.032,.062,seed.z)*smoothstep(.0,.15,u)*(1.-smoothstep(.84,.96,u))*fade;
  VERTEX=size*(vec3(x.x,0.,x.y)*VERTEX.x+vec3(y.x*cos(pitch),sin(pitch),y.y*cos(pitch))*VERTEX.y);
  VERTEX.xz+=drift+vec2(.58*cos(phase*.689)+.2*sin(phase),.473*sin(phase*.75));
  VERTEX.y+=-u*(3.87+seed.z*.59)+.134*cos(.93*phase);
 }
}
void fragment(){
 vec2 p=UV*2.-1.;
 if(dot(p,p)>.96)discard;
 vec3 tint=mix(vec3(.85,.31,.32),vec3(1.,.92,.83),UV.y);
 ALBEDO=tint;
 EMISSION=mix(tint*.19,vec3(2.37,1.72,.78),pollen)*light_filter;
 BACKLIGHT=tint*.67;
}
