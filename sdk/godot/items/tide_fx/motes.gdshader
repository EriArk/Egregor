// SPDX-License-Identifier: MIT
// Godot adaptation of Small Magic 2.2.1, src/spells.js and fx.js.
// Copyright (c) 2026 Patch. See SMALL_MAGIC_LICENSE.txt.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 delta;
uniform float travel;
uniform float power;
uniform int kind;
uniform vec3 tint : source_color;
uniform float spread;
uniform bool orbit;
uniform bool area;
varying vec3 color;
varying float alpha;
void vertex() {
 float seed=UV2.x, phase=UV2.y;
 float span=length(delta);
 float speed=13.+4.*seed;
 float t=fract(travel*speed/max(2.,span)+phase);
 vec3 tangent=normalize(delta+vec3(0.,0.,.001));
 vec3 right=normalize(cross(tangent,vec3(.0001,1.,0.))+.00001);
 vec3 up=cross(right,tangent);
 float a=phase*97.+travel*(seed*6.+3.);
 float width=.056;
 vec3 center=delta*t;
 vec2 uv=UV*2.-1.;
 color=pow(COLOR.rgb,vec3(2.2));
 alpha=power*smoothstep(0.,.14,t)*(1.-smoothstep(.84,1.,t));
 if(area) {
  float radius=spread*sqrt(seed);
  center=vec3(cos(a*.2),0.,sin(a*.2))*radius+vec3(0.,t*(.7+1.35*seed),0.);
 } else if(orbit){
  if (kind==4) center+=(.06+.27*t)*(right*cos(a)+up*sin(a));
  else if(kind==2) center.y+=t*t*.33;
  else if(kind==3) center+=.39*(right*cos(a)+up*sin(a));
  else center+=.10*(right*cos(a)+up*sin(a));
  width=.043;
 } else if(kind==4){
  float journey=span/speed;
  center.y+=.5*7.*journey*journey*t*(1.-t);
  center+=(right*cos(a)+up*sin(a))*(.06+.43*t)*seed;
  width=.106;
 } else if(kind==3){
  float back=phase*3.4;
  center=delta*(1.-min(.99,back/max(span,.2)))+right*((2.*seed-1.)*spread)+up*(t*t*1.6-.55);
  width=.082;
 } else if(kind==2){
  center=delta*(1.-min(.99,t*2.9/max(span,.2)))+right*cos(a)*seed*.28;
  center.y+=t*t*.66+.22*sin(a);
  width=.043;
 } else {
  center+=(right*cos(a)+up*sin(a))*t*seed*.64;
 }
 vec3 eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
 vec3 across=normalize(cross(eye-center,vec3(.00001,1.,0.))+.00001);
 vec3 vertical=normalize(cross(across,eye-center)+.00001);
 float ang=seed*25.+travel*(seed-.5)*18.;
 uv=mat2(vec2(cos(ang),sin(ang)),vec2(-sin(ang),cos(ang)))*uv;
 VERTEX=center+(across*uv.x+vertical*uv.y)*width*(.27+seed*.73);
}
void fragment(){
 vec2 p=UV*2.-1.;
 float profile=1.-smoothstep(.72,1.,abs(p.x)*1.45+abs(p.y));
 if(kind==0) profile=max(profile,1.-smoothstep(.68,1.,abs(p.x)+abs(p.y)*5.));
 if(kind==4 || kind==3)profile=1.-smoothstep(.62,1.,length(p*vec2(1.75,1.)));
 if(kind==2)profile=1.-smoothstep(.21,1.,length(p*vec2(1.,1.58)));
 ALBEDO=mix(color,tint,.23)*1.07;
 ALPHA=profile*alpha;
}
