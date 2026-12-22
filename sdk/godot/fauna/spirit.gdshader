// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 base : source_color;
uniform vec3 velvet : source_color;
uniform vec3 cream : source_color;
uniform vec3 sun : source_color;
uniform vec3 gem : source_color;
uniform vec3 blush : source_color;
uniform int part;
uniform int face_type;
uniform float blink;
uniform bool patterned;
varying vec3 pt;
// Feet are ordered fore left/right, hind left/right. Keep the colour
// coordinates in bind space so markings do not swim during a stride.
uniform vec4 reach;
uniform vec4 lift;
uniform float wave;
uniform float amplitude;
void vertex(){
 pt=VERTEX;
 if(part==0){
  // The mask uses undeformed coordinates even on a long snout.
  float cheek=smoothstep(.108,.253,abs(pt.x));
  if(face_type==1 || face_type==2 || face_type==5){
   VERTEX.x*=1.-.22*cheek;
   VERTEX.z+=.03*smoothstep(.177,.247,pt.z);
  }else if(face_type>=3){
   VERTEX.x*=1.-.31*cheek;
   VERTEX.z-=.054*smoothstep(.153,.267,pt.z);
  }
 }else if(part==1){
  int paw=(pt.x<0.?1:0)+(pt.z<0.?2:0);
  float foot=1.-smoothstep(.07,.3,pt.y);
  VERTEX.z+=reach[paw]*foot;
  VERTEX.y+=lift[paw]*foot;
 }else if(part==3){
  float u=UV.x;
  VERTEX.x+=sin(wave-10.*u)*amplitude*smoothstep(0.,.34,u);
 }
}
float dab(vec2 p, vec2 c,vec2 r){return 1.-smoothstep(.94,1.04,length((p-c)/r));}
float sm(float b,float y){return smoothstep(b-.002,b+.002,y);}
float sq(float v){return v*v;}
void fragment(){
 vec3 p=pt;
 p.x=abs(p.x);
 float x=p.x,y=p.y,z=p.z;
 vec3 f=base;
 float glow=0.;
 ROUGHNESS=.82;SPECULAR=.24;
 if(part==0){
   f=mix(base*.73,base*1.09,smoothstep(-.15,.16,y));
   vec2 q=p.xy;
   float front=smoothstep(.048,.143,z);
   float m=-.062+.023*exp(-sq(x/.06))+.048*smoothstep(.128,.266,x);
   float white=(1.-sm(m,y))*smoothstep(-.087,.046,z);
   f=mix(f,cream*(.71+.29*smoothstep(-.187,-.028,y)),white);
   f=mix(f,blush,.47*front*exp(-sq((x-.157)/.036)-sq((y+.048)/.012)));
   for(int k=0;k<3;k++)f=mix(f,cream,front*dab(q,vec2(.137+.014*float(k),-.041+.005*cos(3.*float(k))),vec2(.0035)));
   vec2 eye=vec2(x-.097,y-.008);
   vec3 light_iris=vec3(.39,.116,.027);
   if(face_type==1 || face_type==2){
    // Lizards and serpents carry a lateral stripe and slit pupils.
    f=mix(f,velvet,.66*smoothstep(.093,.217,x)*(1.-sm(.024,abs(y-.018))));
    f=mix(f,sun,sm(.045,y)*sm(.72,cos(pt.z*64.+x*22.))*.47);
    light_iris=vec3(.93,.51,.038);
    eye=vec2((x-.114)*.93,(y-.017)*1.12);
   }else if(face_type==3){
    eye*=.84;
    light_iris=gem*.64;
    f=mix(f,velvet,front*(1.-sm(.064,length(eye))));
   }else if(face_type==4){
    f=mix(f,cream,front*(1.-smoothstep(.085,.093,length(eye*vec2(.98,.86)))));
    eye*=.79;
    light_iris=vec3(.96,.44,.058);
   }else if(face_type==5){
    f=mix(f,cream,.75*front*(1.-sm(.055,x+.46*y)));
    eye*=1.16;
   }else if(face_type==6){
    eye=vec2(x-.085,y-.007)*1.22;
    f=mix(f,cream,.88*front*(1.-sm(.091,length(eye))));
   }else if(face_type==7){
    f=mix(f,velvet,front*(1.-sm(.079,abs(y+.025))));
    light_iris=gem;
   }
   if(patterned) f=mix(f,sun,sm(.108,y)*sm(.76,cos(pt.x*74.))*front*.63);
   eye.y/=max(.06,1.-blink);
   float rad=length(eye/vec2(.043,.052));
   float rim=front*(1.-smoothstep(.99,1.025,rad));
   vec3 iris=mix(vec3(.012,.006,.013),light_iris,pow(clamp(.5-eye.y*10.,0.,1.),2.));
   iris=mix(iris,vec3(.013,.006,.012),smoothstep(.78,1.,rad));
   iris=mix(iris,vec3(.009,.004,.009),dab(eye,vec2(-.003,.005),vec2(face_type==1 || face_type==2 ? .012:.029,.039)));
   float gleam=dab(eye,vec2(-.01*sign(pt.x),.018),vec2(.011,.012))+.75*dab(eye,vec2(.014*sign(pt.x),-.008),vec2(.0048));
   iris=mix(iris,vec3(1.),gleam);
   glow+=gleam*rim*.42;
   f=mix(f,velvet,front*(1.-smoothstep(.96,1.04,length((eye-vec2(.0,.0018))/vec2(.046,.055)))));
   f=mix(f,iris,rim);ROUGHNESS-=.47*rim;
   if(face_type==0 || face_type==5)f=mix(f,cream,front*dab(vec2(x,y+.24*(x-.106)),vec2(.106,.084),vec2(.031,.0097)));
   float badge=front*(dab(q,vec2(.0,.096),vec2(.012,.029))+dab(vec2(x,y-.37*(x-.034)),vec2(.034,.111),vec2(.008,.015)));
   if(face_type==7){
    badge=dab(q,vec2(.0,.086),vec2(.035,.022))*front;
    f=mix(f,gem,badge);glow+=.68*badge;
    f=mix(f,velvet,front*dab(q,vec2(.0,.086),vec2(.008,.018)));
   }else if(face_type==0 || face_type==2){
    f=mix(f,gem,badge);glow+=badge*.24;
   }
   float curve=-.090-.006*sin(3.14159*x/.039)+x*.15;
   float grin=1.-smoothstep(.00145,.00285,length(vec2(max(0.,x-.044),y-curve)));
   if(face_type!=4 && face_type!=6)f=mix(f,velvet,grin*sm(.213,z));
   f*=.93+.07*sm(.147,z);
 }else if(part==1){
   f=mix(base*.7,base*1.09,smoothstep(.07,.49,y));
   f=mix(f,cream,sm(.174+2.6*sq(x)+.016*sin(y*20.+6.)+.15*smoothstep(.365,.503,y),z)*sm(.147,y));
   f=mix(velvet*mix(.68,1.25,smoothstep(.015,.126,y)),f,sm(.149+.016*sin(z*32.+y*3.)+.008*sin(x*45.),y));
   for(int k=0;k<3;k++){
    float j=float(k);
    f=mix(f,sun,sm(.117,x)*dab(vec2(z,y-.42*z),vec2(-.144+.063*j,.44-.034*j),vec2(.026-.004*j,.014-.002*j)));
   }
   if(patterned)f=mix(f,sun,.41*sm(.32,y)*sm(.56,cos(57.*z+22.*y)));
   f*=.82+.18*smoothstep(.025,.165,y);
   f*=1.-.32*smoothstep(.06,.171,z)*smoothstep(.245,.445,y);
 }else if(part==5){
   f=mix(velvet,gem,smoothstep(.08,.81,UV.x))*(.91+.09*cos(86.*UV.x));
   f=mix(f,cream,sm(.91,UV.x));
 }else if(part==4){
   f=mix(base,sun,sm(.69,UV.x));
   f=mix(f,cream,sm(.76,UV.x));
 }else if(part==3){
   float u=UV.x;
   f=mix(base,velvet,smoothstep(.2,1.,u)*.34);
   f=mix(f,sun,sm(.78,cos(u*58.)));
   f=mix(f,cream,1.-sm(.046,y));
   f=mix(f,gem,sm(.922,u));glow=.21*sm(.922,u);
 }else if(part==2){
   float w=clamp(1.03-y*3.45,.085,1.5);
   f=mix(base,velvet,sm(.179+.014*sin(x*62.+.24),y));
   float inside=length(vec2(x/(.074*w),(y-.078)/.135));
   f=mix(f,mix(blush,velvet,.41*smoothstep(.01,.22,y)),sm(.0,z)*(1.-smoothstep(.89,1.,inside)));
   f=mix(f,cream,sm(0.,z)*sm(.015+.022*cos(x*70.),.067-y)*(1.-smoothstep(.84,.94,inside)));
 }
 ALBEDO=f;
 EMISSION=f*(glow+.045);
}
