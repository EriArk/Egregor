// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
varying vec3 direction;
void vertex(){
 direction=VERTEX;
 POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*VERTEX,1.);
 POSITION.z=CLIP_SPACE_FAR*POSITION.w;
}
uniform float dive = 0.;
uniform float drift = 0.;
float grain(vec2 p){
 vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
 v+=dot(v,v.yzx+19.19);
 return fract((v.x+v.y)*v.z);
}
float mist(vec2 p){
 vec2 b=floor(p),u=fract(p);
 u=u*u*(3.-2.*u);
 return mix(mix(grain(b),grain(b+vec2(1,0)),u.x),mix(grain(b+vec2(0,1)),grain(b+vec2(1)),u.x),u.y);
}
void fragment(){
 vec3 d=normalize(direction);
 vec2 p=d.xy + d.z*vec2(.38,-.17);
 float l=drift*.012;
 float a=mist(p*3.+l)+.45*mist(p*7.-l)+.2*mist(p*18.);
 float h=d.y+.18*sin(5.*d.x+2.*d.z+l)+.28*(a-.8);
 vec3 col=mix(vec3(.008,.011,.064),vec3(.084,.045,.19),(1.-smoothstep(0.,.7,abs(d.y))));
 col+=vec3(.035,.25,.36)*exp(-abs(h-.18)*5.)*a;
 col+=vec3(.62,.19,.21)*pow(max(0.,dot(d,normalize(vec3(-.32,.13,-1.)))),9.)*a;
 for(int i=0;i<5;i++){
  float t=float(i)*.054;
  float u=h-.36-t+.07*sin(d.z*6.+t*19.+l)+t*.4*cos(8.*d.x-l);
  col+=mix(vec3(.065,.58,.55),vec3(.6,.18,.45),t*4.)*(.16*exp(-abs(u)*38.)+.26*exp(-abs(u)*340.))*a;
 }
 vec2 dust=vec2(d.x+.3*d.y,d.z+.72*d.y)*189.;
 float star=grain(floor(dust));
 col+=vec3(.6,.9,1.)*smoothstep(.974,1.,star)*(1.-smoothstep(.0,.14,length(fract(dust)-.5)));
 if(dive>0.){
  vec2 q=d.xy;
  float r=length(q);
  float angle=atan(q.y,q.x);
  float k=1./(.02+r)+drift*5.;
  float ribbon=.5+.5*sin(11.*angle+2.7*sin(3.*angle)+r*7.-drift*2.);
  vec3 light=mix(vec3(.18,.086,.62),vec3(.07,.87,.77),.5+.5*cos(angle*3.+r*6.));
  float streak=mist(vec2(117.*sin(angle)+r*4.,k*.6));
  col=mix(col,light*(.06+ribbon*ribbon*streak*streak*1.8)+vec3(.9,.61,.27)*pow(streak,12.)*4.+vec3(.96,.84,.5)*exp(-r*18.)*3.,dive);
 }
 ALBEDO=OUTPUT_IS_SRGB ? sqrt(col*.44) : col*.58;
}
