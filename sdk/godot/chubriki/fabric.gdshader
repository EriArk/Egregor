// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One palette for every garment, including hands and carried belongings.
uniform vec3 skin : source_color;
uniform vec3 linen : source_color;
uniform vec3 main_dye : source_color;
uniform vec3 trim : source_color;
uniform vec3 trousers : source_color;
uniform vec3 leather : source_color;

varying vec3 cloth;
varying vec3 fibre;

void vertex(){
 int slot=int(round(COLOR.r*255.0));
 vec3 c=skin;
 if (slot==1) c=linen;
 if (slot==2) c=main_dye;
 if (slot==3) c=trim;
 if (slot==4) c=trousers;
 if (slot==5) c=leather;
 if (slot==6) c=vec3(.86,.39,.085); // warm brass
 if (slot==7) c=vec3(1.,.69,.26);
 if (slot==8) c=vec3(1.,.83,.59);
 if (slot==9) c=vec3(.064,.025,.012);
 if (slot==10) c=vec3(.72,.386,.137);
 if (slot==11) c=vec3(.52,.135,.056);
 if (slot==12) c=vec3(.108,.265,.030);
 if (slot==13) c=vec3(.37,.57,.082);
 if (slot==14) c=vec3(1.,.94,.8);
 if (slot==15) c=vec3(.066,.024,.009);
 if (slot==16) c=vec3(.026,.165,.15);
 if (slot==17) c=vec3(.27,.084,.033);
 if (slot==18) c=vec3(.036,.018,.011);
 if (slot==19) c=vec3(.37,.188,.08);
 cloth=c*(COLOR.b/.67);
 fibre=vec3(round(COLOR.g*255.),COLOR.a,float(slot==0));
}

float grain(vec2 p) {
 vec3 p3=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
 p3+=dot(p3,p3.yzx+33.33);
 return fract((p3.x+p3.y)*p3.z)-.5;
}

void fragment(){
 vec2 v=UV;
 vec2 dv=fwidth(v);
 float pixel=max(dv.x,dv.y);
 float close=1.-smoothstep(.28,1.9,pixel);
 float weave=1.-smoothstep(.85,4.9,pixel);
 float sense=1.-smoothstep(1.5,6.,pixel);
 int kind=int(round(fibre.x));
 float value=0.;
 float cloth_rim=.075;
 float metal=0.;
 float rough=.68;
 if (kind==1 || kind==2 || kind==5) {
  float w=sin(v.x*3.8)*sin(v.y*4.1);
  float stripe=abs(fract(v.x*.074)-.5)*2.;
  value+=(w*.095+sin(v.y*3.93)*.04)*close;
  if(kind==2) value+=(sin((stripe*6.+v.y)*1.59)*.105+.054*sin(v.x*.93))*weave;
  if(kind==5) value+=sin(v.x*1.3)*.066*weave;
  value+=grain(floor(v*.8))*.17*close;
  value+=(grain(floor(v*.36))*.10+sin(v.x*.69+v.y*.015)*.03)*sense;
  if(kind==2) value+=sin((stripe*7.+v.y)*.86)*.09*sense;
  rough=.81;
  cloth_rim=.27;
 } else if(kind==3 || kind==7) {
  value+=.16*grain(floor(v*.91))*close;
  value+=.115*grain(floor(v*.28))*sense;
  rough=.49+value*.86;
  if(kind==7) rough+=.16;
 } else if(kind==4) {
  metal=.64;
  rough=mix(.45,.24,fibre.y);
  value+=(grain(floor(v*2.))*.12)*close;
 } else if(kind==6) {
  value+=sin(v.y*2.1)*.048*close+grain(floor(v*.58))*.06*sense;
  rough=.47;
 }
 if(fibre.z>.5) {
  cloth_rim=.19;
  rough=.59;
  BACKLIGHT=skin*vec3(.28,.16,.11);
 }
 if(!FRONT_FACING) NORMAL=-NORMAL;
 ALBEDO=cloth*(1.+value);
 ROUGHNESS=clamp(rough,.18,.98);
 METALLIC=metal;
 SPECULAR=.32+metal*.4;
 RIM=cloth_rim;
 RIM_TINT=.75;
}
