// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Paint the features in head space. The eyelid, iris and glints share a
// single silhouette even at grazing incidence. No additional eye geometry.
uniform int lineage = 0;
uniform vec2 gaze;
uniform float blink;
uniform vec3 feeling; // welcome, curiosity, caution
uniform float speaking;
uniform float light_level = 1.;
varying vec3 point;
void vertex() {
 point = VERTEX;
 VERTEX.x *= 1.0 - .087*VERTEX.y;
 VERTEX.z -= .065*VERTEX.y*VERTEX.y;
}
float spot(vec2 p, vec2 size, float aa) {
 return 1.-smoothstep(1.-aa,1.+aa,length(p/size));
}
float line(float d, float w, float aa) {
 return 1.-smoothstep(w-aa,w+aa,abs(d));
}
void fragment() {
 vec2 p = point.xy;
 float side = sign(p.x);
 float s = abs(p.x);
 float warm=feeling.x;
 float keen=feeling.y;
 float fear=feeling.z;
 float aa=clamp(fwidth(p.y)*.7,.003,.04);
 float front=smoothstep(.01,.27,point.z);
 bool tide = lineage==1;
 bool lamp = lineage==2;
 vec3 glow = tide ? vec3(.18,1.,.85) : lamp ? vec3(1.,.41,.05) : vec3(.09,1.,.7);
 vec3 skin = tide ? vec3(.048,.398,.387) : lamp ? vec3(.21,.044,.133) : vec3(.113,.048,.248);
 vec3 mask = tide ? vec3(.256,.096,.168) : lamp ? vec3(.077,.012,.047) : vec3(.046,.014,.091);
 float border = tide ? .18+.29*sin(3.8*s) : .89-.48*s*s;
 float face=front*(1.-smoothstep(border-.31,border+.17,p.y));
 vec3 dye=mix(skin,mask,face);
 dye=mix(dye,tide?vec3(.81,.47,.257):mask*2.2,front*(1.-smoothstep(-.78,-.19,p.y))*.83);
 vec3 emission=vec3(0.);
 float blush=spot(vec2(s-.57,p.y+.345),vec2(.25,.137),.55)*front;
 dye=mix(dye,vec3(.79,.115,.16),blush*(.14+.31*warm));
 float marks=0.;
 if (tide) {
  marks=line(p.y-.638+.044*point.z,.019,aa);
  for(int i=0;i<3;i++) {
   float f=float(i);
   marks+=front*spot(vec2(s-.49-.092*f,p.y+.35-.035*f+.039*mod(f,2.)),vec2(.03-.003*f),.16);
  }
 } else if (lamp) {
  marks=smoothstep(.45,.79,s)*line(p.y+.82-.47*s*s,.025,aa);
 } else {
  marks=front*(1.-smoothstep(.92,1.06,abs(p.x)/.076+abs(p.y-.583)/.135));
 }
 emission+=marks*glow*light_level*1.55;
 // A rounded outer canthus for Astra, a swept upper lid for Mare.
 vec2 q=vec2(s-.432,p.y+.036);
 q.y-=(tide?.31:.135)*q.x;
 q.x+=(tide?-.11:.095)*q.y;
 float shut=max(blink,.21*warm);
 float wide=1.+.17*keen+.075*fear;
 vec2 radius=vec2(tide?.293:.242,(tide?.218:.29)*wide);
 float curve=.045-.67*q.x*q.x;
 q.y-=mix(0.,curve,shut);
 vec2 eye=q/radius;
 eye.y/=max(.019,1.-shut);
 float open=1.-smoothstep(.76,.99,shut);
 float d=length(eye);
 float outline=(1.-smoothstep(1.-aa*4.,1.+aa*4.,d))*open;
 float wink=line(q.y,.014,aa)*(1.-smoothstep(.17,.224,abs(q.x)))*(1.-open);
 outline=max(outline,wink)*front;
 vec2 iris=vec2((q.x-side*gaze.x*.056)/radius.x,(q.y-.083-gaze.y*.067)/radius.y);
 float id=length(iris);
 float ring=smoothstep(.70,.87,id)*(1.-smoothstep(.955,1.04,d))*(1.-smoothstep(-.45,.2,eye.y));
 vec3 irisCol=tide?vec3(1.,.405,.027):glow;
 vec3 dark=vec3(.009,.003,.015)+.011*max(eye.y,0.)*open;
 float flash=spot(iris-vec2(-side*.296,.19),vec2(.174,.148),.079)+spot(iris-vec2(side*.39,-.28),vec2(.071),.12);
 vec3 eyeColor=mix(dark,irisCol,ring*.96)+vec3(flash*open);
 dye=mix(dye,eyeColor,outline);
 emission+=outline*(irisCol*ring*.64+vec3(flash*open*.86));
 float high=.422+.118*keen+.14*fear*(.48-s)+.05*warm+side*.042*keen;
 float b=p.y-high+2.4*(s-.405)*(s-.405)-.09*(s-.41);
 float brow=line(b,.039-.12*abs(s-.411),aa)*(1.-smoothstep(.139,.214,abs(s-.411)))*front;
 dye=mix(dye,tide?mask*.5:lamp?vec3(.89,.29,.137):vec3(.67,.21,.75),brow);
 float smile=.128+.05*warm-.059*keen-.038*fear;
 vec2 m=vec2(p.x/smile,(p.y+.462-(.046+.029*warm-.084*fear)*pow(abs(p.x)/smile,2.))/(.014+.031*warm+.035*keen+.032*speaking));
 float mouth=spot(m,vec2(1.),.11+aa)*front;
 vec3 lip=mix(vec3(.086,.003,.039),vec3(.97,.22,.36),1.-smoothstep(-.7,-.03,m.y));
 dye=mix(dye,lip,mouth);
 emission+=mouth*lip*.52;
 float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 ALBEDO=dye;
 SPECULAR=mix(.18,.035,outline);
 ROUGHNESS=.79;
 EMISSION=emission+dye*.115+skin*rim*.24;
 // Both the painted face and the vertex palette are authored in linear light.
 // Compatibility shades in sRGB and sums reflected and emitted light there.
 if (OUTPUT_IS_SRGB) {
  ALBEDO=sqrt(max(dye,vec3(0.)));
  EMISSION=.73*sqrt(max(EMISSION,vec3(0.)));
 }
}
