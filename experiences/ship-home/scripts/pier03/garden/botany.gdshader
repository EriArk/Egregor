// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/leaf_wind.gdshaderinc"
uniform sampler2D bark : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D ridges : filter_linear_mipmap,repeat_enable;
uniform sampler2D ripple : filter_linear_mipmap,repeat_enable;
uniform vec3 light_filter=vec3(1.);
varying vec3 position;
varying vec3 normal;
varying vec3 local_point;
varying float variety;

void vertex(){
 if(INSTANCE_CUSTOM.w>.5){
  VERTEX.y-=1.68*(1.-smoothstep(.61,1.39,length(MODELVIEW_MATRIX[3].xyz)));
 }
 vec3 p=VERTEX*length(MODEL_MATRIX[1].xyz);
 float phase=INSTANCE_CUSTOM.z*6.283185;
 float gust=sin(p.x*1.62+p.z*.81-TIME*2.12+phase)+.51*sin(p.z*2.84-TIME*1.52+p.y*.43+phase);
 VERTEX.xz+=local_wind(MODEL_MATRIX)*(.086*COLOR.a*gust/max(.38,length(MODEL_MATRIX[0].xyz)));
 local_point=p;
 position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 variety=INSTANCE_CUSTOM.z;
}

void fragment(){
 vec3 n=normalize(normal);
 vec3 tint=COLOR.rgb;
 float kind=UV2.x;
 // Match the colour of solid leaves, flowers and fruit to the sprigs
 // on GLES. Bark has its own source_color texture and separate gain.
 if(OUTPUT_IS_SRGB && (kind<.5 || kind>1.5))tint=sqrt(tint);
 float wrap=.24;
 float rough=.78;
 vec3 glow=vec3(0.);
 vec2 xz=local_point.xz+local_point.y*vec2(.66,.32);
 float noise=texture(ripple,xz*.31).r;
 if(kind<.5){
  float rib=abs(UV.x-.5);
  float vein=(1.-smoothstep(.006,.028,rib))*.26;
  vein+=.19*(1.-smoothstep(.0,.37,abs(sin((UV.y-.46*rib)*18.85))))*(.86-rib);
  tint*=vec3(.94,.98,.83)*(.78+.34*noise+.15*variety+vein);
  tint+=vec3(.039,.044,.017)*vein;
  glow=tint*vec3(.16,.144,.064)*(.36+.73*max(0.,n.y));
  rough=.63;
  wrap=.54;
 }else if(kind<1.5){
  vec2 tex=UV*vec2(.97,1.29);
  vec3 d=texture(bark,tex).rgb;
  vec2 r=texture(ridges,tex).xy*2.-1.;
  vec3 tx=dFdx(position)*dFdy(tex.y)-dFdy(position)*dFdx(tex.y);
  tx*=sign(dFdx(tex.x)*dFdy(tex.y)-dFdx(tex.y)*dFdy(tex.x));
  tx/=max(.000001,length(tx));
  vec3 ty=cross(n,tx);
  float micro=texture(ripple,xz*1.29).r;
  float patch=.64*noise+.36*micro-.45+n.y*.37;
  tint=(d*vec3(1.99,1.61,1.17)+vec3(.021,.014,.005))*tint;
  tint=mix(tint,vec3(.092,.134,.012)*(.53+.93*micro),smoothstep(.19,.35,patch)*.79);
  n=normalize(n+(r.x*tx+r.y*ty)*1.17);
  glow=tint*vec3(.143,.072,.024)*(.7+.61*n.y);
  wrap=.025;
 }else if(kind<2.5){
  float streak=.73+.13*sin(UV.x*31.41593)+.07*cos(UV.x*75.3982);
  tint*=.98+.146*streak;
  glow=tint*(.105+.071*streak);
  rough=.51;
  wrap=.65;
 }else if(kind<3.5){
  float freckles=texture(ripple,xz*6.71).r;
  float dimple=1.-smoothstep(.0,.18,UV.y)+smoothstep(.84,1.,UV.y);
  tint*=vec3(.96,.86,.81)*(.92+.21*noise-.39*dimple);
  tint=mix(tint,vec3(.946,.675,.36),.49*smoothstep(.84,.95,freckles));
  glow=tint*vec3(.2,.138,.05)*(.54+.37*n.y);
  rough=.39;
  wrap=.13;
 }else if(kind>5.5){
  tint*=.93+.26*noise;
  glow=tint*vec3(.19,.18,.23);
  rough=.32;
  wrap=.35;
 }else if(kind>4.5){
  tint*=.89+.19*noise;
  glow=tint*.077;
  wrap=.37;
 }
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);
 ALBEDO=tint;
 BACKLIGHT=tint*vec3(1.15,.95,.54)*wrap;
 EMISSION=glow*light_filter;
 SPECULAR=.27;
 ROUGHNESS=rough;
}
