// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Eyelids, wet corner, glints and pupil share a single shaded surface.
// Coordinates come from the rest skull so features turn with the actor.
uniform int lineage;
uniform int mark;
uniform int eye;
uniform int pigment;
uniform vec2 gaze;
uniform float blink;
uniform vec3 feeling;
uniform float speaking;
uniform float light_level=1.;
varying vec3 point;

varying float crown;
void vertex(){
 point=vec3(UV,UV2.x);
 crown=UV2.y;
}

float spot(vec2 p,vec2 span,float aa){
 return 1.-smoothstep(1.-aa,1.+aa,length(p/span));
}
float stroke(float d,float w,float aa){
 return 1.-smoothstep(w-aa,w+aa,abs(d));
}
float veil(vec2 p,float w,float h){
 vec2 q=p/vec2(w,h);
 return exp(-dot(q,q));
}
float grain(vec2 p){
 vec3 v=fract(vec3(p.xyx)*vec3(.103,.113,.138));
 v+=dot(v,v.yzx+19.19);
 return fract((v.x+v.y)*v.z)-.5;
}

void fragment(){
 bool mare=lineage==1;
 bool bell=lineage==2;
 vec2 p=point.xy;
 float s=abs(p.x);
 float side=sign(p.x);
 float front=smoothstep(.13,.44,point.z);
 float aa=clamp(fwidth(p.y)*.69,.0025,.043);
 float joy=feeling.x;
 float interest=feeling.y;
 float fear=feeling.z;
 float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.8);
 vec3 luminous=mare?vec3(.082,.92,.83):bell?vec3(1.,.29,.023):vec3(.14,.97,.64);
 vec3 skin=mare?vec3(.065,.274,.231):bell?vec3(.191,.039,.061):vec3(.127,.055,.238);
 vec3 velvet=mare?vec3(.143,.054,.071):bell?vec3(.089,.019,.032):vec3(.072,.027,.108);
 vec3 tint=pigment==0?vec3(1.):pigment==1?vec3(.82,1.09,1.16):vec3(1.22,.94,.87);
 float edge=mare?.022+.35*sin(3.78*s):bell?.349-.36*s*s:.932-.34*s*s;
 float mask=front*(1.-smoothstep(edge-.426,edge+.24,p.y));
 vec3 dye=mix(skin,velvet,mask);
 float cheeks=front*(1.-smoothstep(-.69,-.151,p.y));
 vec3 chin=mare?vec3(.701,.393,.229):bell?vec3(.319,.042,.054):vec3(.155,.049,.121);
 dye=mix(dye,chin,cheeks*(mare?.81:.54));
 dye=mix(dye,skin*.44,smoothstep(.75,.99,-p.y)*.48);
 // Soft ambient occlusion under the crest and over each eye socket.
 float x0=eye==1?.444:eye==2?.519:.491;
 vec2 q=vec2(s-x0,p.y+.059);
 float slope=(mare?.19:bell?.074:.015)+(eye==2?.073:0.);
 q.y-=slope*q.x;
 float socket=front*veil(q-vec2(.031,.13),.39,.279);
 dye*=1.-.38*socket;
 dye+=skin*rim*.18;
 dye+=front*veil(vec2(s-.645,p.y+.306),.193,.142)*vec3(.145,.021,.010)*(.39+.71*joy);
 float snout=front*veil(vec2(s,p.y+.272),.166,.108);
 dye*=1.-snout*.26;
 dye+=front*veil(vec2(p.x+.019,p.y+.226),.045,.031)*vec3(.115,.043,.021);
 if(mare)dye*=1.-.43*front*spot(vec2(s-.04,p.y+.282),vec2(.014,.009),.54);
 dye=mix(dye,skin*(mare?.95:1.24),smoothstep(.0,.31,crown));
 dye+=skin*.41*smoothstep(.23,1.,crown);
 dye*=tint;
 float pores=grain(floor(p*119.))*(1.-smoothstep(.006,.016,aa));
 dye*=1.+.146*pores;
 vec3 emission=vec3(0.);
 // Living landmarks remain distinct among members of one lineage.
 float glyph=0.;
 if(mare){
  glyph=stroke(p.y-.637+.031*point.z,.031,aa);
  for(int i=0;i<5;i++){
   float f=float(i);
   float cx=.491+.085*mod(f,3.)+.032*step(2.9,f);
   float cy=-.383+.049*mod(f,2.)-.083*step(2.9,f);
   if(mark==1){cx=.478+.059*f;cy=-.428+.044*sin(f*1.56);}
   if(mark==2){cx=.577+.102*cos(f*1.26);cy=-.393+.072*sin(f*1.26);}
   glyph+=front*spot(vec2(s-cx,p.y-cy),vec2(.028-.008*mod(f,2.)),.15+aa*10.);
  }
 }else if(bell){
  float jaw=stroke(p.y+.98-.426*s*s,.018,aa);
  glyph=jaw*smoothstep(.557,.879,s)*front*.58;
  if(mark==1)glyph+=front*spot(vec2(s-.642,p.y+.369),vec2(.032,.067),.16);
  if(mark==2)glyph+=front*(spot(vec2(s-.536,p.y+.431),vec2(.022),.16)+spot(vec2(s-.65,p.y+.388),vec2(.031),.16));
  dye*=1.-.43*smoothstep(.148,.522,p.y);
  emission+=luminous*(.058*rim+.116*smoothstep(.62,.99,-p.y));
 }else{
  glyph=front*(1.-smoothstep(.91,1.04,s/.085+abs(p.y-.593)/.149));
  if(mark==1)glyph+=front*spot(vec2(s-.158,p.y-.589),vec2(.032),.12);
  if(mark==2)glyph+=front*stroke(s/.137+abs(p.y-.587)/.216-1.,.052,.051);
 }
 emission+=min(1.,glyph)*luminous*(.31+.8*light_level);
 // Soft double sweep for Astra, a narrow arc for the other two.
 float high=.424+.082*interest+.14*fear*(.53-s)+.034*joy+side*.057*interest;
 float t=(s-.491)/.281;
 float arc=p.y-high+.155*t*t-.014*t;
 float taper=max(0.,1.-t*t);
 float brow=stroke(arc,.042*taper,aa);
 if(!mare&&!bell)brow+=stroke(arc-.077-.02*taper,.023*taper,aa);
 brow*=front*(1.-smoothstep(.89,1.01,abs(t)));
 vec3 brow_dye=mare?vec3(.1,.017,.054):bell?vec3(.032,.004,.018):vec3(.57,.139,.825);
 dye=mix(dye,brow_dye,brow);
 if(!mare&&!bell)emission+=brow*brow_dye*.195*light_level;
 // Almond profile: a fine point near the muzzle, with a fuller outer arc.
 float width=(eye==1?.278:eye==2?.293:.308);
 float x=q.x/width;
 float shut=max(blink,.106*joy);
 float open=1.-smoothstep(.735,.983,shut);
 float height=(mare?.213:bell?.256:.301)*(1.+.105*interest+.095*fear);
 float curve=.047-.083*x*x;
 float y=q.y-curve*shut;
 float arc_h=sqrt(max(0.,1.-x*x))*(1.-shut)*height;
 float upper=arc_h*(1.+.304*x);
 float lower=arc_h*(.94-.046*x);
 float d=max(abs(x)*width-width,max(y-upper,-y-lower));
 float cover=front*(1.-smoothstep(-aa,aa,d))*open;
 float edge_lash=stroke(y-upper,.015+.017*taper,aa)*(1.-smoothstep(.926,1.032,abs(x)));
 float lower_lash=stroke(y+lower,.009,aa)*(1.-smoothstep(.919,1.029,abs(x)));
 float lash=stroke(q.y-.09-.087*(x-.91),.021*clamp((1.28-x)*2.95,0.,1.),aa)
  *smoothstep(.81,.94,x)*(1.-smoothstep(1.,1.27,x));
 vec2 wick=vec2(q.x-.23*gaze.x*side+.029,q.y-.058-.166*gaze.y);
 float radius=(mare?.202:.226)*(eye==2?.886:1.);
 float iris_dist=length(wick)/radius;
 float iris=smoothstep(.942,1.024,iris_dist);
 vec3 iris_dye=mare||bell?vec3(.803,.322,.028):vec3(.122,.725,.334);
 if(pigment==1)iris_dye=mix(iris_dye,vec3(.479,.793,.972),.196);
 iris_dye*=1.-.46*smoothstep(.066,.29,q.y);
 vec3 dark=vec3(.007,.002,.006)+vec3(.026,.018,.023)*smoothstep(.109,.24,-q.y);
 float wet=spot(wick-vec2(-side*.066,.028),vec2(.04,.044),.095+aa*7.);
 float gleam=wet+.57*spot(wick-vec2(side*.074,.105),vec2(.012),.2+aa*13.);
 vec3 eye_dye=mix(dark,iris_dye,iris);
 eye_dye*=mix(.62,1.,smoothstep(.0,.072,upper-y));
 dye=mix(dye,eye_dye+vec3(gleam),cover);
 emission=mix(emission,iris*iris_dye*.365+vec3(gleam)*1.54,cover);
 float lid=max(max(edge_lash,lower_lash),lash)*open;
 lid=max(lid,(1.-open)*stroke(y,.014,aa)*(1.-smoothstep(.79,.928,abs(x))))*front;
 dye=mix(dye,vec3(.008,.001,.007),lid);
 emission*=1.-lid;
 float smile=.174+.027*joy+.021*interest-.042*fear;
 float u=p.x/smile;
 float lip_arc=(.052+.023*joy-.087*fear)*u*u;
 float speak=.022+.026*joy-.005*interest+.041*speaking;
 float v=p.y+.479-lip_arc;
 float mouth=spot(vec2(u,v/speak),vec2(1.),.14+aa*4.)*front;
 vec3 lip=mix(vec3(.026,.001,.008),vec3(.85,.138,.198),1.-smoothstep(-.64,.07,v/speak));
 dye=mix(dye,lip,mouth);
 emission+=mouth*lip*.45;
 ALBEDO=dye;
 SPECULAR=mix(.21,.096,cover);
 ROUGHNESS=mix(.755,.35,cover);
 EMISSION=emission+dye*.088+skin*rim*.29;
 if(OUTPUT_IS_SRGB){
  ALBEDO=sqrt(max(dye,vec3(0.)));
  EMISSION=.73*sqrt(max(EMISSION,vec3(0.)));
 }
}
